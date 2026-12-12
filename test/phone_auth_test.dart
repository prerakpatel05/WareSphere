import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/screens/complete_phone_profile_screen.dart';
import 'package:waresphere/screens/login_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/utils/validators.dart';

class _TestPhoneAuthProvider extends AuthProvider {
  User? _activeUser;
  String? _linkedPhone;
  String? _pendingPhone;
  bool _codeSent = false;
  bool _needsProfileCompletion = false;
  String? _err;
  bool _failNextOtp = false;

  final List<(String e164, bool isLinking, bool forceResend)> sendCalls = [];
  final List<String> verifyCalls = [];
  final List<String> linkCalls = [];
  final List<(String name, String? dept)> completedProfiles = [];

  _TestPhoneAuthProvider({User? initialUser})
      : _activeUser = initialUser,
        _linkedPhone = initialUser?.phone;

  @override
  User? get currentUser => _activeUser;

  @override
  User? get profileUser => _activeUser;

  @override
  bool get isLoggedIn => _activeUser != null;

  @override
  bool get isInitializing => false;

  @override
  bool get isLoading => false;

  @override
  String? get error => _err;

  @override
  bool get isPhoneCodeSent => _codeSent;

  @override
  String? get pendingPhoneNumber => _pendingPhone;

  @override
  bool get needsPhoneProfileCompletion => _needsProfileCompletion;

  @override
  String? get linkedPhoneNumber => _linkedPhone ?? _activeUser?.phone;

  @override
  bool get hasLinkedPhone => (linkedPhoneNumber?.isNotEmpty ?? false);

  void failNextVerify(String message) {
    _failNextOtp = true;
    _err = null;
    _nextFailMsg = message;
  }

  String _nextFailMsg = 'Invalid code';

  @override
  Future<bool> sendPhoneOtp({
    required String e164Phone,
    bool isLinking = false,
    bool forceResend = false,
  }) async {
    sendCalls.add((e164Phone, isLinking, forceResend));
    _pendingPhone = e164Phone;
    _codeSent = true;
    _err = null;
    notifyListeners();
    return true;
  }

  @override
  Future<bool> verifyPhoneOtp(String smsCode) async {
    verifyCalls.add(smsCode);
    if (_failNextOtp) {
      _failNextOtp = false;
      _err = _nextFailMsg;
      notifyListeners();
      return false;
    }
    _codeSent = false;
    _needsProfileCompletion = true;
    notifyListeners();
    return true;
  }

  @override
  Future<bool> linkPhoneWithOtp(String smsCode) async {
    linkCalls.add(smsCode);
    if (_failNextOtp) {
      _failNextOtp = false;
      _err = _nextFailMsg;
      notifyListeners();
      return false;
    }
    _linkedPhone = _pendingPhone;
    _activeUser = _activeUser?.copyWith(phone: _pendingPhone);
    _codeSent = false;
    notifyListeners();
    return true;
  }

  @override
  Future<bool> completePhoneWorkerProfile({
    required String name,
    String? department,
  }) async {
    completedProfiles.add((name, department));
    _needsProfileCompletion = false;
    notifyListeners();
    return true;
  }

  @override
  void resetPhoneAuthState() {
    _codeSent = false;
    _pendingPhone = null;
    _err = null;
    notifyListeners();
  }
}

class _StubTaskProvider extends TaskProvider {
  @override
  List<Task> get allTasks => const [];
}

class _FakeFirebaseAuth extends Fake implements fb_auth.FirebaseAuth {
  final fb_auth.FirebaseAuthException? verificationFailure;

  _FakeFirebaseAuth({this.verificationFailure});

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    fb_auth.PhoneMultiFactorInfo? multiFactorInfo,
    required fb_auth.PhoneVerificationCompleted verificationCompleted,
    required fb_auth.PhoneVerificationFailed verificationFailed,
    required fb_auth.PhoneCodeSent codeSent,
    required fb_auth.PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    fb_auth.MultiFactorSession? multiFactorSession,
  }) async {
    if (verificationFailure != null) {
      verificationFailed(verificationFailure!);
    }
  }
}

class _FakeFirestore extends Fake implements FirebaseFirestore {}

void main() {
  test('Validators normalize +91 default and validate 6-digit OTPs', () {
    expect(Validators.countryCodes.first.code, '+91');
    expect(Validators.normalizeE164Phone('+91', '98765 43210'), '+919876543210');
    expect(Validators.normalizeE164Phone('+91', '09876543210'), '+919876543210');
    expect(Validators.normalizeE164Phone('+91', '12345'), isNull);
    expect(Validators.normalizeE164Phone('+1', '4155550199'), '+14155550199');

    expect(Validators.phoneForCountry('1234', '+91'), isNotNull);
    expect(Validators.phoneForCountry('9876543210', '+91'), isNull);

    expect(Validators.otpCode(''), 'Verification code is required');
    expect(Validators.otpCode('12345'), 'Enter the 6-digit verification code');
    expect(Validators.otpCode('123456'), isNull);
  });

  test('User.fromFirestore supports phone-only profile without email', () {
    final phoneWorker = User.fromFirestore(
      'uid_phone_1',
      {
        'name': 'Ravi Kumar',
        'role': 'worker',
        'status': 'pending',
        'isActive': false,
        'phone': '+919999900001',
      },
      requireActive: false,
    );

    expect(phoneWorker.email, isEmpty);
    expect(phoneWorker.phone, '+919999900001');
    expect(phoneWorker.displayContact, '+919999900001');
    expect(phoneWorker.role, UserRole.worker);
    expect(phoneWorker.status, AccountStatus.pending);
    expect(phoneWorker.isActive, isFalse);
  });

  testWidgets('LoginScreen supports +91 Phone OTP login, resend countdown, and error handling alongside Email', (tester) async {
    final auth = _TestPhoneAuthProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    // Email tab stays available by default
    expect(find.text('Email'), findsNWidgets(2)); // segment + label
    expect(find.text('Sign In'), findsOneWidget);

    // Switch to Phone mode
    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();

    expect(find.text('+91 (IN)'), findsOneWidget);

    // Invalid number blocked
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number'), '1234');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
    expect(auth.sendCalls, isEmpty);

    // Valid +91 number sends OTP and triggers countdown
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number'), '9999900001');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();

    expect(auth.sendCalls, [('+919999900001', false, false)]);
    expect(find.text('6-digit OTP'), findsOneWidget);
    expect(find.text('Resend in 60s'), findsOneWidget);

    // Resend stays disabled while countdown runs; enables after 60s
    await tester.pump(const Duration(seconds: 60));
    expect(find.text("Didn't receive a code?"), findsOneWidget);

    await tester.tap(find.text('Resend OTP'));
    await tester.pump();
    expect(auth.sendCalls.last, ('+919999900001', false, true));

    // Advance countdown to clear timer cleanly after resend, and test error handling
    await tester.pump(const Duration(seconds: 60));
    auth.failNextVerify('Invalid 6-digit verification code. Check and try again.');

    await tester.enterText(find.widgetWithText(TextFormField, '6-digit OTP'), '000000');
    await tester.tap(find.text('Verify & Sign In'));
    await tester.pump();
    expect(find.textContaining('Invalid 6-digit verification code'), findsNWidgets(2)); // banner + snackbar

    // Dismiss snackbar before tapping Verify & Sign In again
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Valid verification transitions to profile completion for new phone worker
    await tester.enterText(find.widgetWithText(TextFormField, '6-digit OTP'), '123456');
    await tester.ensureVisible(find.text('Verify & Sign In'));
    await tester.tap(find.text('Verify & Sign In'));
    await tester.pump();
    expect(auth.verifyCalls, ['000000', '123456']);
    expect(auth.needsPhoneProfileCompletion, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    auth.dispose();
  });

  testWidgets('CompletePhoneProfileScreen creates pending worker profile without email', (tester) async {
    final auth = _TestPhoneAuthProvider()
      ..sendPhoneOtp(e164Phone: '+919999900001');
    await auth.verifyPhoneOtp('123456');

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: CompletePhoneProfileScreen()),
      ),
    );
    await tester.pump();

    expect(find.textContaining('+919999900001'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Full Name *'), 'Sita Sharma');
    await tester.enterText(find.widgetWithText(TextFormField, 'Department (optional)'), 'Dispatch');
    await tester.tap(find.text('Submit for Approval'));
    await tester.pump();

    expect(auth.completedProfiles, [('Sita Sharma', 'Dispatch')]);
    expect(auth.needsPhoneProfileCompletion, isFalse);
    auth.dispose();
  });

  testWidgets('ProfileScreen allows linking phone while preserving original UID', (tester) async {
    final existingAdmin = User(
      id: 'uid_original_admin',
      email: 'admin@waresphere.test',
      name: 'Alice Admin',
      role: UserRole.admin,
      status: AccountStatus.active,
      isActive: true,
      createdAt: DateTime(2026, 12, 9),
    );
    final auth = _TestPhoneAuthProvider(initialUser: existingAdmin);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<TaskProvider>(create: (_) => _StubTaskProvider()),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();

    await tester.ensureVisible(find.text('Link Phone'));
    await tester.pumpAndSettle();
    expect(find.text('Link Phone'), findsOneWidget);
    await tester.tap(find.text('Link Phone'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number'), '9999900002');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();

    expect(auth.sendCalls, [('+919999900002', true, false)]);

    await tester.enterText(find.widgetWithText(TextFormField, '6-digit OTP'), '123456');
    await tester.tap(find.text('Verify & Link Phone'));
    await tester.pumpAndSettle();

    expect(auth.linkCalls, ['123456']);
    expect(auth.currentUser?.id, 'uid_original_admin');
    expect(auth.linkedPhoneNumber, '+919999900002');
    expect(find.text('Verified'), findsOneWidget);

    auth.dispose();
  });

  test('AuthProvider sanitizes and captures verificationFailed error code & diagnostic', () async {
    final sanitized = AuthProvider.sanitizePhoneAuthDiagnostic(
      'App rejected for +919876543210 with key AIzaSyExample12345 and otp=123456 token:abc.def',
    );
    expect(sanitized, isNotNull);
    expect(sanitized, contains('[REDACTED_NUMBER]'));
    expect(sanitized, contains('[REDACTED_KEY]'));
    expect(sanitized, contains('[REDACTED]'));
    expect(sanitized, isNot(contains('9876543210')));
    expect(sanitized, isNot(contains('123456')));
    expect(sanitized, isNot(contains('AIzaSyExample12345')));

    final fakeAuth = _FakeFirebaseAuth(
      verificationFailure: fb_auth.FirebaseAuthException(
        code: 'app-not-authorized',
        message: 'Caller not authorized for +919876543210 (key AIzaSyDummySecretKey)',
      ),
    );
    final provider = AuthProvider(auth: fakeAuth, firestore: _FakeFirestore());

    final ok = await provider.sendPhoneOtp(e164Phone: '+919876543210');
    expect(ok, isFalse);
    expect(provider.lastPhoneAuthErrorCode, 'app-not-authorized');
    expect(provider.lastPhoneAuthErrorMessage, isNot(contains('9876543210')));
    expect(provider.lastPhoneAuthErrorMessage, isNot(contains('AIzaSyDummySecretKey')));
    expect(provider.error, contains('[app-not-authorized]'));

    provider.resetPhoneAuthState();
    expect(provider.lastPhoneAuthErrorCode, isNull);
    expect(provider.lastPhoneAuthErrorMessage, isNull);
    provider.dispose();
  });
}
