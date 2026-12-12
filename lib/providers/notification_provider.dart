import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/user.dart';

/// Manages live Firestore in-app alerts bound to the signed-in user.
/// Cancels subscriptions immediately on sign-out or account switch.
class NotificationProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  NotificationProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  String? _error;
  String? _boundUserId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _alertsSub;
  bool _isDisposed = false;

  List<AppNotification> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  @visibleForTesting
  bool get hasActiveListener => _alertsSub != null;

  @visibleForTesting
  Stream<List<AppNotification>>? watchAlertsOverride;

  StreamSubscription<List<AppNotification>>? _testAlertsSub;

  /// Binds a live Firestore listener for alerts targeted at [user.id].
  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null) {
      if (_boundUserId == null && _alertsSub == null && _testAlertsSub == null && _notifications.isEmpty) {
        return;
      }
      _cancelSubscriptions();
      _boundUserId = null;
      _notifications = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && (_alertsSub != null || _testAlertsSub != null)) {
      return;
    }

    _cancelSubscriptions();
    _boundUserId = user.id;
    _notifications = [];
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    if (watchAlertsOverride != null) {
      _testAlertsSub = watchAlertsOverride!.listen(
        (list) {
          if (_isDisposed || _boundUserId != user.id) return;
          _notifications = [...list]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          _isLoading = false;
          _error = null;
          notifyListeners();
        },
        onError: (_) {
          if (_isDisposed || _boundUserId != user.id) return;
          _isLoading = false;
          _error = 'Failed to load alerts.';
          notifyListeners();
        },
      );
      return;
    }

    _alertsSub = _firestore
        .collection('alerts')
        .where('targetUserId', isEqualTo: user.id)
        .snapshots()
        .listen(
      (snap) {
        if (_isDisposed || _boundUserId != user.id) return;
        final list = snap.docs
            .map((doc) => AppNotification.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _notifications = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUserId != user.id) return;
        _isLoading = false;
        _error = 'Failed to load alerts.';
        notifyListeners();
      },
    );
  }

  /// Kept for caller compatibility; snapshots keep alerts updated in real time.
  Future<void> loadNotifications(String userId) async {
    if (_isDisposed || userId.isEmpty) return;
    if (_boundUserId == userId && (_alertsSub != null || _testAlertsSub != null)) {
      return;
    }
    if (watchAlertsOverride != null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore
          .collection('alerts')
          .where('targetUserId', isEqualTo: userId)
          .get();
      if (_isDisposed) return;
      _notifications = snap.docs
          .map((doc) => AppNotification.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _error = null;
    } catch (_) {
      _error = 'Failed to load alerts.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> markRead(String notificationId) async {
    final uid = _boundUserId;
    if (uid == null) return;
    final target = _notifications.where((n) => n.id == notificationId).firstOrNull;
    if (target == null || target.isRead || target.targetUserId != uid) return;

    await _firestore.collection('alerts').doc(notificationId).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllRead() async {
    final uid = _boundUserId;
    if (uid == null) return;
    final unread = _notifications
        .where((n) => !n.isRead && n.targetUserId == uid)
        .toList();
    if (unread.isEmpty) return;

    for (var i = 0; i < unread.length; i += 450) {
      final end = (i + 450).clamp(0, unread.length);
      final batch = _firestore.batch();
      for (final alert in unread.sublist(i, end)) {
        batch.update(_firestore.collection('alerts').doc(alert.id), {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> refresh() async {
    final uid = _boundUserId;
    if (uid == null || uid.isEmpty || watchAlertsOverride != null) return;
    final snap = await _firestore
        .collection('alerts')
        .where('targetUserId', isEqualTo: uid)
        .get();
    if (_isDisposed || _boundUserId != uid) return;
    _notifications = snap.docs
        .map((doc) => AppNotification.fromFirestore(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
  }

  void _cancelSubscriptions() {
    _alertsSub?.cancel();
    _alertsSub = null;
    _testAlertsSub?.cancel();
    _testAlertsSub = null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelSubscriptions();
    super.dispose();
  }
}
