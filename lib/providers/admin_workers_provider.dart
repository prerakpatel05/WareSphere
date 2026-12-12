import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/user.dart';

/// Streams Firestore worker profiles (`users` where `role == 'worker'`) for
/// active admins and provides approve, deactivate, and reactivate actions.
class AdminWorkersProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  AdminWorkersProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<User> _workers = [];
  bool _isLoading = false;
  String? _error;

  String? _boundAdminId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _workersSub;
  bool _isDisposed = false;

  List<User> get allWorkers => _workers;
  List<User> get pendingWorkers =>
      _workers.where((w) => w.status == AccountStatus.pending).toList();
  List<User> get activeWorkers =>
      _workers.where((w) => w.status == AccountStatus.active && w.isActive).toList();
  List<User> get inactiveWorkers =>
      _workers.where((w) => w.status == AccountStatus.inactive).toList();
  bool get isLoading => _isLoading;
  String? get error => _error;

  @visibleForTesting
  bool get hasActiveListener => _workersSub != null;

  List<User> workersForStatus(AccountStatus status) {
    switch (status) {
      case AccountStatus.pending:
        return pendingWorkers;
      case AccountStatus.active:
        return activeWorkers;
      case AccountStatus.inactive:
        return inactiveWorkers;
    }
  }

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null || user.role != UserRole.admin) {
      if (_boundAdminId == null && _workersSub == null && _workers.isEmpty) {
        return;
      }
      _workersSub?.cancel();
      _workersSub = null;
      _boundAdminId = null;
      _workers = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundAdminId == user.id && _workersSub != null) {
      return;
    }

    _workersSub?.cancel();
    _boundAdminId = user.id;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _workersSub = _firestore
        .collection('users')
        .where('role', isEqualTo: UserRole.worker.name)
        .snapshots()
        .listen(
      (snap) {
        if (_isDisposed || _boundAdminId != user.id) return;
        final list = <User>[];
        for (final doc in snap.docs) {
          try {
            list.add(User.fromFirestore(doc.id, doc.data(), requireActive: false));
          } catch (_) {
            // Skip malformed profile docs.
          }
        }
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _workers = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundAdminId != user.id) return;
        _isLoading = false;
        _error = 'Failed to load worker accounts.';
        notifyListeners();
      },
    );
  }

  Future<void> loadWorkers() async {
    if (_isDisposed || _boundAdminId == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore
          .collection('users')
          .where('role', isEqualTo: UserRole.worker.name)
          .get();
      if (_isDisposed) return;
      final list = <User>[];
      for (final doc in snap.docs) {
        try {
          list.add(User.fromFirestore(doc.id, doc.data(), requireActive: false));
        } catch (_) {}
      }
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _workers = list;
      _error = null;
    } catch (_) {
      _error = 'Failed to load worker accounts.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> approveWorker(String workerUid) async {
    final adminId = _boundAdminId;
    if (adminId == null) throw StateError('Active admin required.');
    await _firestore.collection('users').doc(workerUid).update({
      'status': AccountStatus.active.name,
      'isActive': true,
      'approvedBy': adminId,
      'approvedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deactivateWorker(String workerUid) async {
    final adminId = _boundAdminId;
    if (adminId == null) throw StateError('Active admin required.');
    await _firestore.collection('users').doc(workerUid).update({
      'status': AccountStatus.inactive.name,
      'isActive': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> reactivateWorker(String workerUid) async {
    final adminId = _boundAdminId;
    if (adminId == null) throw StateError('Active admin required.');
    await _firestore.collection('users').doc(workerUid).update({
      'status': AccountStatus.active.name,
      'isActive': true,
      'approvedBy': adminId,
      'approvedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _workersSub?.cancel();
    _workersSub = null;
    super.dispose();
  }
}
