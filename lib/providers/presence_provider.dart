import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker_presence.dart';

/// Manages worker foreground heartbeats to `worker_presence/{uid}` and
/// real-time presence streaming for active admins.
class PresenceProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  final Duration _heartbeatInterval;
  final DateTime Function() _now;
  final Future<void> Function(User worker)? _heartbeatWriterOverride;
  final Future<void> Function(User worker, String status)? _presenceWriterOverride;

  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  PresenceProvider({
    FirebaseFirestore? firestore,
    Duration heartbeatInterval = const Duration(minutes: 1),
    DateTime Function()? now,
    Future<void> Function(User worker)? heartbeatWriter,
    Future<void> Function(User worker, String status)? presenceWriter,
  })  : _firestoreOverride = firestore,
        _heartbeatInterval = heartbeatInterval,
        _now = now ?? DateTime.now,
        _heartbeatWriterOverride = heartbeatWriter,
        _presenceWriterOverride = presenceWriter;

  User? _boundUser;
  bool _isForeground = true;
  Timer? _heartbeatTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _presenceSub;

  Map<String, WorkerPresence> _presenceByWorker = {};
  bool _isLoading = false;
  String? _error;
  bool _isDisposed = false;

  Map<String, WorkerPresence> get presenceByWorker =>
      Map.unmodifiable(_presenceByWorker);
  bool get isLoading => _isLoading;
  String? get error => _error;

  @visibleForTesting
  bool get hasHeartbeatTimer => _heartbeatTimer != null;

  @visibleForTesting
  bool get hasAdminListener => _presenceSub != null;

  @visibleForTesting
  bool get isForeground => _isForeground;

  @visibleForTesting
  String? get boundUserId => _boundUser?.id;

  DateTime currentTime() => _now();

  WorkerPresence? presenceFor(String workerUid) => _presenceByWorker[workerUid];

  bool isWorkerActiveNow(String workerUid) =>
      _presenceByWorker[workerUid]?.isActiveNow(_now()) ?? false;

  String presenceStatusFor(String workerUid) =>
      _presenceByWorker[workerUid]?.statusLabel(_now()) ?? 'No activity yet';

  bool _isActiveWorker(User? user) =>
      user != null &&
      user.role == UserRole.worker &&
      user.isActive &&
      user.status == AccountStatus.active;

  bool _isActiveAdmin(User? user) =>
      user != null &&
      user.role == UserRole.admin &&
      user.isActive &&
      user.status == AccountStatus.active;

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (!_isActiveWorker(user) && !_isActiveAdmin(user)) {
      final hadState = _boundUser != null ||
          _heartbeatTimer != null ||
          _presenceSub != null ||
          _presenceByWorker.isNotEmpty ||
          _isLoading ||
          _error != null;
      _stopHeartbeatTimer();
      _stopAdminListener();
      _boundUser = null;
      _presenceByWorker = {};
      _isLoading = false;
      _error = null;
      if (hadState) {
        Future.microtask(() {
          if (!_isDisposed) notifyListeners();
        });
      }
      return;
    }

    final activeUser = user!;
    if (_boundUser?.id == activeUser.id && _boundUser?.role == activeUser.role) {
      _boundUser = activeUser;
      return;
    }

    // Account switched or role changed: tear down previous session state first.
    _stopHeartbeatTimer();
    _stopAdminListener();
    _presenceByWorker = {};
    _boundUser = activeUser;

    if (_isActiveAdmin(activeUser)) {
      _startAdminListener(activeUser.id);
    } else if (_isActiveWorker(activeUser)) {
      _isLoading = false;
      _error = null;
      if (_isForeground) {
        _startHeartbeatLoopAndPulse();
      }
    }
  }

  /// Sends an immediate inactive update on background and an immediate
  /// active check-in on resume (while keeping the 1-minute foreground loop).
  void handleAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;
    final nextForeground = state == AppLifecycleState.resumed;
    if (nextForeground == _isForeground) return;
    _isForeground = nextForeground;

    if (!_isForeground) {
      _stopHeartbeatTimer();
      final worker = _boundUser;
      if (_isActiveWorker(worker)) {
        unawaited(_writePresence(worker!, status: WorkerPresence.statusInactive));
      }
      return;
    }

    if (_isActiveWorker(_boundUser)) {
      _startHeartbeatLoopAndPulse();
    }
  }

  void _startHeartbeatLoopAndPulse() {
    _stopHeartbeatTimer();
    if (!_isForeground || !_isActiveWorker(_boundUser)) return;
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      unawaited(_sendHeartbeat());
    });
    unawaited(_sendHeartbeat());
  }

  void _stopHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _stopAdminListener() {
    _presenceSub?.cancel();
    _presenceSub = null;
  }

  Future<void> _sendHeartbeat() async {
    final user = _boundUser;
    if (_isDisposed || !_isForeground || !_isActiveWorker(user)) return;
    await _writePresence(user!, status: WorkerPresence.statusOnline);
  }

  Future<void> _writePresence(User worker, {required String status}) async {
    if (_isDisposed) return;
    try {
      if (_presenceWriterOverride != null) {
        await _presenceWriterOverride!(worker, status);
      } else if (_heartbeatWriterOverride != null) {
        if (status == WorkerPresence.statusOnline) {
          await _heartbeatWriterOverride!(worker);
        }
      } else {
        await _firestore
            .collection('worker_presence')
            .doc(worker.id)
            .set(
              WorkerPresence.heartbeatData(
                uid: worker.id,
                name: worker.name,
                status: status,
              ),
            );
      }
    } on FirebaseException catch (e) {
      // Log only plugin/error code in debug builds (never UIDs, emails, or names).
      if (kDebugMode) {
        debugPrint('Presence heartbeat failed (${e.plugin}/${e.code})');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Presence heartbeat failed (${e.runtimeType})');
      }
    }
  }

  /// Sends a single immediate heartbeat if the current user is an active
  /// foreground worker (useful for explicit tests).
  @visibleForTesting
  Future<void> sendHeartbeatNow() => _sendHeartbeat();

  void _startAdminListener(String adminUid) {
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _presenceSub = _firestore
        .collection('worker_presence')
        .snapshots()
        .listen(
      (snap) {
        if (_isDisposed || _boundUser?.id != adminUid) return;
        final next = <String, WorkerPresence>{};
        for (final doc in snap.docs) {
          try {
            next[doc.id] = WorkerPresence.fromFirestore(doc.id, doc.data());
          } catch (_) {
            // Skip malformed presence docs.
          }
        }
        _presenceByWorker = next;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUser?.id != adminUid) return;
        _isLoading = false;
        _error = 'Failed to stream worker presence.';
        notifyListeners();
      },
    );
  }

  Future<void> loadPresence() async {
    if (_isDisposed || !_isActiveAdmin(_boundUser)) return;
    final adminUid = _boundUser!.id;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('worker_presence').get();
      if (_isDisposed || _boundUser?.id != adminUid) return;
      final next = <String, WorkerPresence>{};
      for (final doc in snap.docs) {
        try {
          next[doc.id] = WorkerPresence.fromFirestore(doc.id, doc.data());
        } catch (_) {}
      }
      _presenceByWorker = next;
      _error = null;
    } catch (_) {
      _error = 'Failed to load worker presence.';
    }
    if (_isDisposed || _boundUser?.id != adminUid) return;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopHeartbeatTimer();
    _stopAdminListener();
    super.dispose();
  }
}
