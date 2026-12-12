import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/user.dart';

/// Manages Firebase authentication state and a live listener on `users/{uid}`
/// so admin approval or deactivation updates the session without re-login.
class AuthProvider extends ChangeNotifier {
  final fb_auth.FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;

  fb_auth.FirebaseAuth get _auth => _authOverride ?? fb_auth.FirebaseAuth.instance;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  AuthProvider({
    fb_auth.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _authOverride = auth,
        _firestoreOverride = firestore;

  /// Active authenticated user; `null` while pending, deactivated, or signed out.
  User? _currentUser;

  /// Latest Firestore profile for the signed-in Firebase Auth account (including
  /// pending or recently deactivated states) so the UI updates live.
  User? _profileUser;

  /// Holds an authenticated phone user before their pending worker profile is created.
  fb_auth.User? _pendingPhoneAuthUser;
  String? _linkedPhoneNumber;
  String? _phoneVerificationId;
  int? _phoneResendToken;
  String? _phonePendingNumber;
  bool _phoneCodeSent = false;
  String? _lastPhoneAuthErrorCode;
  String? _lastPhoneAuthErrorMessage;

  bool _isLoading = false;
  bool _isInitializing = true;
  bool _manualAuthInProgress = false;
  String? _error;
  StreamSubscription<fb_auth.User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;
  String? _listeningUid;
  bool _isDisposed = false;

  User? get currentUser => _currentUser;
  User? get profileUser => _profileUser;
  AccountStatus? get accountStatus => _profileUser?.status;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get error => _error;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.role == UserRole.admin;
  bool get isPendingApproval =>
      _currentUser == null && _profileUser?.status == AccountStatus.pending;
  bool get isDeactivated =>
      _currentUser == null && _profileUser?.status == AccountStatus.inactive;
  bool get needsPhoneProfileCompletion =>
      _currentUser == null &&
      _profileUser == null &&
      _pendingPhoneAuthUser != null;
  String? get pendingPhoneNumber =>
      _pendingPhoneAuthUser?.phoneNumber ?? _phonePendingNumber;
  bool get isPhoneCodeSent => _phoneCodeSent;
  String? get lastPhoneAuthErrorCode => _lastPhoneAuthErrorCode;
  String? get lastPhoneAuthErrorMessage => _lastPhoneAuthErrorMessage;
  String? get linkedPhoneNumber {
    final p = _linkedPhoneNumber ?? _currentUser?.phone ?? _profileUser?.phone;
    return (p != null && p.trim().isNotEmpty) ? p.trim() : null;
  }

  bool get hasLinkedPhone => linkedPhoneNumber != null;

  @visibleForTesting
  bool get hasProfileListener => _profileSub != null;

  @visibleForTesting
  Stream<User?>? profileStreamOverride;
  StreamSubscription<User?>? _testProfileSub;

  /// Optional cleanup callback executed right before signing out of Firebase Auth.
  Future<void> Function()? beforeLogoutCallback;

  /// Subscribes to `authStateChanges` and streams `users/{uid}` in real time.
  Future<void> initialize() async {
    if (_authSub != null) return;

    final initialCompleter = Completer<void>();
    _authSub = _auth.authStateChanges().listen(
      (fbUser) async {
        await _handleAuthStateChange(fbUser);
        if (!initialCompleter.isCompleted) {
          initialCompleter.complete();
        }
      },
      onError: (Object err) {
        _cancelProfileSub();
        _currentUser = null;
        _profileUser = null;
        _error = 'Authentication session check failed.';
        _isInitializing = false;
        notifyListeners();
        if (!initialCompleter.isCompleted) {
          initialCompleter.complete();
        }
      },
    );

    await initialCompleter.future;
  }

  Future<void> _handleAuthStateChange(fb_auth.User? fbUser) async {
    if (_manualAuthInProgress) return;

    if (fbUser == null) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _pendingPhoneAuthUser = null;
      _linkedPhoneNumber = null;
      _isInitializing = false;
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
      return;
    }

    _linkedPhoneNumber = fbUser.phoneNumber;
    _isLoading = true;
    if (!_isDisposed) notifyListeners();

    try {
      final doc = await _firestore.collection('users').doc(fbUser.uid).get();
      if (!doc.exists || doc.data() == null) {
        final hasPhoneOnly =
            (fbUser.phoneNumber?.isNotEmpty ?? false) &&
            (fbUser.email == null || fbUser.email!.isEmpty);
        if (hasPhoneOnly) {
          _cancelProfileSub();
          _currentUser = null;
          _profileUser = null;
          _pendingPhoneAuthUser = fbUser;
          _error = null;
        } else {
          throw const FormatException(
            'User profile not found. Contact your administrator.',
          );
        }
      } else {
        final profile = User.fromFirestore(
          fbUser.uid,
          doc.data()!,
          fallbackEmail: fbUser.email,
          fallbackPhone: fbUser.phoneNumber,
          fallbackCreatedAt: fbUser.metadata.creationTime,
          requireActive: false,
        );
        if (profile.status == AccountStatus.inactive) {
          _cancelProfileSub();
          _currentUser = null;
          _profileUser = null;
          _pendingPhoneAuthUser = null;
          _error = 'This account is inactive. Contact your administrator.';
          await _safeSignOut();
        } else {
          _pendingPhoneAuthUser = null;
          _applyProfileSnapshot(profile);
          _startProfileListener(fbUser);
          _error = null;
        }
      }
    } catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _pendingPhoneAuthUser = null;
      _error = _friendlyError(e);
      await _safeSignOut();
    } finally {
      _isLoading = false;
      _isInitializing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void _applyProfileSnapshot(User profile) {
    _profileUser = profile;
    if (profile.isActive && profile.status == AccountStatus.active) {
      _currentUser = profile;
    } else {
      // Pending or deactivated: clear active session so ProxyProviders cancel listeners.
      _currentUser = null;
    }
  }

  void _startProfileListener(fb_auth.User fbUser) {
    if (_listeningUid == fbUser.uid && (_profileSub != null || _testProfileSub != null)) {
      return;
    }
    _cancelProfileSub();
    _listeningUid = fbUser.uid;

    if (profileStreamOverride != null) {
      _testProfileSub = profileStreamOverride!.listen((user) {
        if (_isDisposed || _listeningUid != fbUser.uid) return;
        if (user == null) {
          _currentUser = null;
          _profileUser = null;
        } else {
          _applyProfileSnapshot(user);
        }
        notifyListeners();
      });
      return;
    }

    _profileSub = _firestore.collection('users').doc(fbUser.uid).snapshots().listen(
      (doc) {
        if (_isDisposed || _listeningUid != fbUser.uid) return;
        if (!doc.exists || doc.data() == null) {
          _cancelProfileSub();
          _currentUser = null;
          _profileUser = null;
          _error = 'User profile not found. Contact your administrator.';
          _safeSignOut();
          notifyListeners();
          return;
        }

        try {
          final parsed = User.fromFirestore(
            fbUser.uid,
            doc.data()!,
            fallbackEmail: fbUser.email,
            fallbackPhone: fbUser.phoneNumber,
            fallbackCreatedAt: fbUser.metadata.creationTime,
            requireActive: false,
          );
          _applyProfileSnapshot(parsed);
          _error = null;
          notifyListeners();
        } catch (e) {
          _cancelProfileSub();
          _currentUser = null;
          _profileUser = null;
          _error = _friendlyError(e);
          _safeSignOut();
          notifyListeners();
        }
      },
      onError: (Object e) {
        if (_isDisposed || _listeningUid != fbUser.uid) return;
        _cancelProfileSub();
        _currentUser = null;
        _profileUser = null;
        _error = _friendlyError(e);
        _safeSignOut();
        notifyListeners();
      },
    );
  }

  @visibleForTesting
  void bindProfileStreamForTest(String uid, Stream<User?> stream) {
    _cancelProfileSub();
    _listeningUid = uid;
    _testProfileSub = stream.listen((user) {
      if (_isDisposed || _listeningUid != uid) return;
      if (user == null) {
        _currentUser = null;
        _profileUser = null;
      } else {
        _applyProfileSnapshot(user);
      }
      notifyListeners();
    });
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    _manualAuthInProgress = true;
    notifyListeners();

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        _error = 'Sign-in failed. Please try again.';
        return false;
      }

      final profile = await _loadProfileDoc(fbUser);
      if (profile.status == AccountStatus.inactive) {
        _cancelProfileSub();
        _currentUser = null;
        _profileUser = null;
        _error = 'This account is inactive. Contact your administrator.';
        await _safeSignOut();
        return false;
      }

      _pendingPhoneAuthUser = null;
      _linkedPhoneNumber = fbUser.phoneNumber;
      _applyProfileSnapshot(profile);
      _startProfileListener(fbUser);
      _error = null;
      return true;
    } on fb_auth.FirebaseAuthException catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _error = _mapAuthError(e);
      return false;
    } catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _error = _friendlyError(e);
      await _safeSignOut();
      return false;
    } finally {
      _manualAuthInProgress = false;
      _isLoading = false;
      _isInitializing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Registers a new Firebase Auth user and creates its own pending worker
  /// profile in `users/{uid}` awaiting administrator approval.
  Future<bool> signup({
    required String email,
    required String password,
    required String name,
    UserRole role = UserRole.worker,
    String? phone,
    String? department,
  }) async {
    if (role != UserRole.worker) {
      _error = 'Self-registration is available for worker accounts only.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _error = null;
    _manualAuthInProgress = true;
    notifyListeners();

    fb_auth.User? createdUser;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdUser = credential.user;
      if (createdUser == null) {
        _error = 'Sign-up failed. Please try again.';
        return false;
      }

      final trimmedEmail = email.trim();
      final trimmedName = name.trim();
      final trimmedPhone = phone?.trim();
      final trimmedDept = department?.trim();

      await _firestore.collection('users').doc(createdUser.uid).set({
        'id': createdUser.uid,
        'email': trimmedEmail,
        'name': trimmedName,
        'role': UserRole.worker.name,
        'status': AccountStatus.pending.name,
        'isActive': false,
        if (trimmedPhone != null && trimmedPhone.isNotEmpty) 'phone': trimmedPhone,
        if (trimmedDept != null && trimmedDept.isNotEmpty) 'department': trimmedDept,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final pendingProfile = User(
        id: createdUser.uid,
        email: trimmedEmail,
        name: trimmedName,
        role: UserRole.worker,
        status: AccountStatus.pending,
        isActive: false,
        createdAt: DateTime.now(),
        phone: (trimmedPhone != null && trimmedPhone.isNotEmpty) ? trimmedPhone : null,
        department: (trimmedDept != null && trimmedDept.isNotEmpty) ? trimmedDept : null,
      );
      _applyProfileSnapshot(pendingProfile);
      _startProfileListener(createdUser);
      _error = null;
      return true;
    } on fb_auth.FirebaseAuthException catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _error = _mapAuthError(e);
      return false;
    } catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          await _safeSignOut();
        }
      }
      _error = _friendlyError(e);
      return false;
    } finally {
      _manualAuthInProgress = false;
      _isLoading = false;
      _isInitializing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Redacts phone numbers, OTP codes, and API keys/tokens from Firebase Auth
  /// diagnostic messages before storing or logging in debug builds.
  @visibleForTesting
  static String? sanitizePhoneAuthDiagnostic(String? raw) {
    if (raw == null) return null;
    var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return null;
    text = text.replaceAll(RegExp(r'AIza[0-9A-Za-z_-]+'), '[REDACTED_KEY]');
    text = text.replaceAll(
      RegExp(
        r'\b(token|secret|otp|verificationId)\s*[:=]\s*[^\s,;]+',
        caseSensitive: false,
      ),
      '[REDACTED]',
    );
    text = text.replaceAll(
      RegExp(r'\+?\d[\d\s\-()]{4,}\d'),
      '[REDACTED_NUMBER]',
    );
    if (text.length > 240) {
      text = '${text.substring(0, 237)}...';
    }
    return text;
  }

  void _capturePhoneAuthFailure(fb_auth.FirebaseAuthException e) {
    _lastPhoneAuthErrorCode = e.code;
    _lastPhoneAuthErrorMessage = sanitizePhoneAuthDiagnostic(e.message);
    if (kDebugMode) {
      debugPrint(
        'PhoneAuth failure: code=${e.code} detail=${_lastPhoneAuthErrorMessage ?? 'none'}',
      );
    }
  }

  /// Sends an SMS verification code via Firebase Phone Auth.
  Future<bool> sendPhoneOtp({
    required String e164Phone,
    bool isLinking = false,
    bool forceResend = false,
  }) async {
    _isLoading = true;
    _error = null;
    _lastPhoneAuthErrorCode = null;
    _lastPhoneAuthErrorMessage = null;
    if (!forceResend) {
      _phoneCodeSent = false;
      _phoneVerificationId = null;
    }
    _phonePendingNumber = e164Phone;
    notifyListeners();

    if (kDebugMode) {
      debugPrint(
        'PhoneAuth sendPhoneOtp: e164Valid=${e164Phone.startsWith('+')} '
        'charLen=${e164Phone.length} isLinking=$isLinking forceResend=$forceResend',
      );
    }

    final completer = Completer<bool>();
    void finish(bool value) {
      if (!completer.isCompleted) completer.complete(value);
    }

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: e164Phone,
        timeout: const Duration(seconds: 60),
        forceResendingToken: forceResend ? _phoneResendToken : null,
        verificationCompleted: (credential) async {
          if (_isDisposed) {
            finish(false);
            return;
          }
          final ok = isLinking
              ? await _completePhoneLinking(credential)
              : await _completePhoneSignIn(credential);
          finish(ok);
        },
        verificationFailed: (e) {
          if (_isDisposed) {
            finish(false);
            return;
          }
          _capturePhoneAuthFailure(e);
          _error = _mapPhoneVerificationError(e);
          _isLoading = false;
          notifyListeners();
          finish(false);
        },
        codeSent: (verificationId, resendToken) {
          if (_isDisposed) {
            finish(false);
            return;
          }
          _phoneVerificationId = verificationId;
          _phoneResendToken = resendToken;
          _phoneCodeSent = true;
          _error = null;
          _lastPhoneAuthErrorCode = null;
          _lastPhoneAuthErrorMessage = null;
          _isLoading = false;
          notifyListeners();
          finish(true);
        },
        codeAutoRetrievalTimeout: (verificationId) {
          _phoneVerificationId = verificationId;
        },
      );
      return await completer.future;
    } on fb_auth.FirebaseAuthException catch (e) {
      _capturePhoneAuthFailure(e);
      _error = _mapPhoneVerificationError(e);
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
      return false;
    } catch (e) {
      _lastPhoneAuthErrorCode = 'unexpected-error';
      _lastPhoneAuthErrorMessage = sanitizePhoneAuthDiagnostic(e.toString());
      if (kDebugMode) {
        debugPrint(
          'PhoneAuth unexpected error: detail=${_lastPhoneAuthErrorMessage ?? 'none'}',
        );
      }
      _error = 'Failed to start phone verification.';
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
      return false;
    }
  }

  /// Signs in (or advances a new worker to profile completion) using the 6-digit OTP.
  Future<bool> verifyPhoneOtp(String smsCode) async {
    final verificationId = _phoneVerificationId;
    if (verificationId == null || verificationId.isEmpty) {
      _error = 'Request a verification code first.';
      notifyListeners();
      return false;
    }
    final credential = fb_auth.PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
    return _completePhoneSignIn(credential);
  }

  Future<bool> _completePhoneSignIn(fb_auth.PhoneAuthCredential credential) async {
    _isLoading = true;
    _error = null;
    _manualAuthInProgress = true;
    notifyListeners();

    try {
      final result = await _auth.signInWithCredential(credential);
      final fbUser = result.user;
      if (fbUser == null) {
        _error = 'Phone sign-in failed. Please try again.';
        return false;
      }

      _linkedPhoneNumber = fbUser.phoneNumber ?? _phonePendingNumber;
      final doc = await _firestore.collection('users').doc(fbUser.uid).get();
      if (!doc.exists || doc.data() == null) {
        // First-time phone user: gather worker profile details before creating pending doc.
        _cancelProfileSub();
        _currentUser = null;
        _profileUser = null;
        _pendingPhoneAuthUser = fbUser;
        _error = null;
        return true;
      }

      final profile = User.fromFirestore(
        fbUser.uid,
        doc.data()!,
        fallbackEmail: fbUser.email,
        fallbackPhone: fbUser.phoneNumber ?? _phonePendingNumber,
        fallbackCreatedAt: fbUser.metadata.creationTime,
        requireActive: false,
      );
      if (profile.status == AccountStatus.inactive) {
        _cancelProfileSub();
        _currentUser = null;
        _profileUser = null;
        _pendingPhoneAuthUser = null;
        _error = 'This account is inactive. Contact your administrator.';
        await _safeSignOut();
        return false;
      }

      _pendingPhoneAuthUser = null;
      _phoneCodeSent = false;
      _phoneVerificationId = null;
      _applyProfileSnapshot(profile);
      _startProfileListener(fbUser);
      _error = null;
      return true;
    } on fb_auth.FirebaseAuthException catch (e) {
      _capturePhoneAuthFailure(e);
      _error = _mapPhoneVerificationError(e);
      return false;
    } catch (e) {
      _cancelProfileSub();
      _currentUser = null;
      _profileUser = null;
      _pendingPhoneAuthUser = null;
      _error = _friendlyError(e);
      await _safeSignOut();
      return false;
    } finally {
      _manualAuthInProgress = false;
      _isLoading = false;
      _isInitializing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Creates the `users/{uid}` pending worker profile for a newly verified phone user.
  /// Always sets `role: 'worker'`, `status: 'pending'`, and `isActive: false`.
  Future<bool> completePhoneWorkerProfile({
    required String name,
    String? department,
  }) async {
    final fbUser = _pendingPhoneAuthUser ?? _auth.currentUser;
    if (fbUser == null) {
      _error = 'No verified phone session found. Sign in again.';
      notifyListeners();
      return false;
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      _error = 'Full name is required.';
      notifyListeners();
      return false;
    }

    final phone = fbUser.phoneNumber ?? _phonePendingNumber;
    if (phone == null || phone.trim().isEmpty) {
      _error = 'Verified phone number is missing.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final userDocRef = _firestore.collection('users').doc(fbUser.uid);
      final existingDoc = await userDocRef.get();
      if (existingDoc.exists && existingDoc.data() != null) {
        final existing = User.fromFirestore(
          fbUser.uid,
          existingDoc.data()!,
          fallbackEmail: fbUser.email,
          fallbackPhone: phone,
          fallbackCreatedAt: fbUser.metadata.creationTime,
          requireActive: false,
        );
        _pendingPhoneAuthUser = null;
        _applyProfileSnapshot(existing);
        _startProfileListener(fbUser);
        return true;
      }

      final trimmedDept = department?.trim();
      await userDocRef.set({
        'id': fbUser.uid,
        'email': fbUser.email ?? '',
        'name': trimmedName,
        'role': UserRole.worker.name,
        'status': AccountStatus.pending.name,
        'isActive': false,
        'phone': phone.trim(),
        if (trimmedDept != null && trimmedDept.isNotEmpty) 'department': trimmedDept,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final pendingProfile = User(
        id: fbUser.uid,
        email: fbUser.email ?? '',
        name: trimmedName,
        role: UserRole.worker,
        status: AccountStatus.pending,
        isActive: false,
        createdAt: DateTime.now(),
        phone: phone.trim(),
        department: (trimmedDept != null && trimmedDept.isNotEmpty) ? trimmedDept : null,
      );
      _pendingPhoneAuthUser = null;
      _phoneCodeSent = false;
      _phoneVerificationId = null;
      _applyProfileSnapshot(pendingProfile);
      _startProfileListener(fbUser);
      _error = null;
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Links a phone credential to the currently signed-in account, preserving its UID.
  Future<bool> linkPhoneWithOtp(String smsCode) async {
    final verificationId = _phoneVerificationId;
    if (verificationId == null || verificationId.isEmpty) {
      _error = 'Request a verification code first.';
      notifyListeners();
      return false;
    }
    final credential = fb_auth.PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
    return _completePhoneLinking(credential);
  }

  Future<bool> _completePhoneLinking(fb_auth.PhoneAuthCredential credential) async {
    final fbUser = _auth.currentUser;
    if (fbUser == null || _currentUser == null) {
      _error = 'You must be signed in to link a phone number.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await fbUser.linkWithCredential(credential);
      final linkedUser = result.user ?? fbUser;
      final linkedPhone = linkedUser.phoneNumber ?? _phonePendingNumber ?? '';
      _linkedPhoneNumber = linkedPhone;
      _phoneCodeSent = false;
      _phoneVerificationId = null;

      if (linkedPhone.isNotEmpty) {
        try {
          await _firestore.collection('users').doc(linkedUser.uid).update({
            'phone': linkedPhone,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // Even if profile doc sync is deferred by rules deployment, Auth linking succeeded.
        }
        _currentUser = _currentUser?.copyWith(phone: linkedPhone);
        _profileUser = _profileUser?.copyWith(phone: linkedPhone);
      }
      _error = null;
      return true;
    } on fb_auth.FirebaseAuthException catch (e) {
      _capturePhoneAuthFailure(e);
      _error = _mapPhoneVerificationError(e);
      return false;
    } catch (e) {
      _error = _friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void resetPhoneAuthState() {
    _phoneVerificationId = null;
    _phoneResendToken = null;
    _phonePendingNumber = null;
    _phoneCodeSent = false;
    _error = null;
    _lastPhoneAuthErrorCode = null;
    _lastPhoneAuthErrorMessage = null;
    notifyListeners();
  }

  /// Loads `users/{uid}` from Firestore and validates its role and status.
  Future<User> _loadProfileDoc(fb_auth.User fbUser) async {
    final doc = await _firestore.collection('users').doc(fbUser.uid).get();
    if (!doc.exists || doc.data() == null) {
      throw const FormatException(
        'User profile not found. Contact your administrator.',
      );
    }

    return User.fromFirestore(
      fbUser.uid,
      doc.data()!,
      fallbackEmail: fbUser.email,
      fallbackPhone: fbUser.phoneNumber,
      fallbackCreatedAt: fbUser.metadata.creationTime,
      requireActive: false,
    );
  }

  /// Client profile self-edits remain denied by Firestore security rules.
  Future<void> updateProfile(User updated) async {
    _error = 'Profile changes are managed by an administrator.';
    notifyListeners();
  }

  Future<void> logout() async {
    if (beforeLogoutCallback != null) {
      try {
        await beforeLogoutCallback!();
      } catch (_) {}
    }
    _cancelProfileSub();
    _error = null;
    _currentUser = null;
    _profileUser = null;
    _pendingPhoneAuthUser = null;
    _linkedPhoneNumber = null;
    _phoneVerificationId = null;
    _phoneResendToken = null;
    _phonePendingNumber = null;
    _phoneCodeSent = false;
    _lastPhoneAuthErrorCode = null;
    _lastPhoneAuthErrorMessage = null;
    await _safeSignOut();
    if (!_isDisposed) notifyListeners();
  }

  void _cancelProfileSub() {
    _profileSub?.cancel();
    _profileSub = null;
    _testProfileSub?.cancel();
    _testProfileSub = null;
    _listeningUid = null;
  }

  Future<void> _safeSignOut() async {
    try {
      await _auth.signOut();
    } catch (_) {}
  }

  String _mapPhoneVerificationError(fb_auth.FirebaseAuthException e) {
    final sanitized = sanitizePhoneAuthDiagnostic(e.message);
    switch (e.code) {
      case 'invalid-phone-number':
      case 'invalid-verification-code':
      case 'session-expired':
      case 'code-expired':
      case 'credential-already-in-use':
      case 'provider-already-linked':
      case 'requires-recent-login':
      case 'quota-exceeded':
      case 'too-many-requests':
      case 'network-request-failed':
        return _mapAuthError(e);
      default:
        return sanitized == null
            ? 'Phone verification failed [${e.code}].'
            : 'Phone verification failed [${e.code}]: $sanitized';
    }
  }

  String _mapAuthError(fb_auth.FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Authentication.';
      case 'invalid-phone-number':
        return 'Enter a valid phone number with country code.';
      case 'invalid-verification-code':
        return 'Invalid 6-digit verification code. Check and try again.';
      case 'session-expired':
      case 'code-expired':
        return 'Verification code expired. Please resend OTP.';
      case 'credential-already-in-use':
        return 'This phone number is already linked to another account.';
      case 'provider-already-linked':
        return 'A phone number is already linked to this account.';
      case 'requires-recent-login':
        return 'Please sign out and sign in again before linking a phone number.';
      case 'quota-exceeded':
        return 'SMS verification quota exceeded. Try again later.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'too-many-requests':
        return 'Too many failed attempts. Try again later.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  String _friendlyError(Object e) {
    if (e is FormatException) return e.message;
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') {
        return 'Access denied while loading your user profile.';
      }
      if (e.code == 'unavailable') {
        return 'Unable to reach Firestore. Check your internet connection.';
      }
      return e.message ?? 'Failed to load user profile.';
    }
    return 'Unable to verify user profile.';
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authSub?.cancel();
    _cancelProfileSub();
    super.dispose();
  }
}
