import 'package:flutter/foundation.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/services/data_service.dart';

/// Manages in-app notification state.
class NotificationProvider extends ChangeNotifier {
  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  String _userId = '';

  List<AppNotification> get notifications => _notifications;
  bool get isLoading => _isLoading;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> loadNotifications(String userId) async {
    _userId = userId;
    _isLoading = true;
    notifyListeners();
    _notifications = await DataService.instance.getNotificationsForUser(userId);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> markRead(String notificationId) async {
    await DataService.instance.markNotificationRead(notificationId);
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    if (_userId.isEmpty) return;
    await DataService.instance.markAllNotificationsRead(_userId);
    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_userId.isEmpty) return;
    await loadNotifications(_userId);
  }
}
