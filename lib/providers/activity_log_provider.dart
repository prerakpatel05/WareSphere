import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/user.dart';

/// Streams live Firestore activity logs for active admins and clears listeners
/// on sign-out or account switch.
class ActivityLogProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  ActivityLogProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<ActivityLog> _logs = [];
  bool _isLoading = false;
  String? _error;

  String? _boundAdminId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _logsSub;
  bool _isDisposed = false;

  List<ActivityLog> get logs => _logs;
  bool get isLoading => _isLoading;
  String? get error => _error;

  @visibleForTesting
  bool get hasActiveListener => _logsSub != null;

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null || user.role != UserRole.admin) {
      if (_boundAdminId == null && _logsSub == null && _logs.isEmpty) {
        return;
      }
      _logsSub?.cancel();
      _logsSub = null;
      _boundAdminId = null;
      _logs = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundAdminId == user.id && _logsSub != null) {
      return;
    }

    _logsSub?.cancel();
    _boundAdminId = user.id;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _logsSub = _firestore
        .collection('activity_logs')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .listen(
      (snap) {
        if (_isDisposed || _boundAdminId != user.id) return;
        _logs = snap.docs
            .map((doc) => ActivityLog.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundAdminId != user.id) return;
        _isLoading = false;
        _error = 'Failed to stream activity logs.';
        notifyListeners();
      },
    );
  }

  Future<void> loadLogs() async {
    if (_isDisposed || _boundAdminId == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore
          .collection('activity_logs')
          .orderBy('timestamp', descending: true)
          .limit(100)
          .get();
      if (_isDisposed) return;
      _logs = snap.docs
          .map((doc) => ActivityLog.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _error = null;
    } catch (_) {
      _error = 'Failed to load activity logs.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _logsSub?.cancel();
    _logsSub = null;
    super.dispose();
  }
}
