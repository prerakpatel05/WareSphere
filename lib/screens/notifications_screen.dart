import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/utils/helpers.dart';

/// In-app notifications / Worker alert page.
/// Fully responsive down to 320px width.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifProv = context.watch<NotificationProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifProv.unreadCount > 0)
            TextButton(onPressed: notifProv.markAllRead, child: const Text('Mark all read')),
        ],
      ),
      // FIX: SafeArea prevents content from sitting under system bars.
      body: SafeArea(
        child: notifProv.isLoading
            ? const Center(child: CircularProgressIndicator())
            : notifProv.notifications.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.notifications_none_rounded, size: 64, color: theme.colorScheme.onSurface.withAlpha(80)),
                    const SizedBox(height: 16),
                    Text('No notifications yet', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurface.withAlpha(130))),
                    const SizedBox(height: 6),
                    Text("You're all caught up!", style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(100))),
                  ]))
                // FIX: ListView.separated with bottom padding for nav bar clearance
                : RefreshIndicator(
                    onRefresh: notifProv.refresh,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 80),
                      itemCount: notifProv.notifications.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: theme.colorScheme.outlineVariant.withAlpha(100)),
                      itemBuilder: (ctx, i) {
                        final n = notifProv.notifications[i];
                        return _NotificationTile(notification: n, onTap: () => notifProv.markRead(n.id));
                      },
                    ),
                  ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  const _NotificationTile({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUnread = !notification.isRead;
    final color = _typeColor(notification.type);

    return InkWell(
      onTap: onTap,
      child: Container(
        color: isUnread ? color.withAlpha(12) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon — fixed width, never clips text
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(color: color.withAlpha(25), shape: BoxShape.circle),
              child: Icon(_typeIcon(notification.type), color: color, size: 20),
            ),
            const SizedBox(width: 12),
            // Text — Flexible prevents overflow on narrow screens (320px)
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: Text(notification.title,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: isUnread ? FontWeight.bold : FontWeight.normal),
                        overflow: TextOverflow.ellipsis)),
                    if (isUnread) ...[
                      const SizedBox(width: 8),
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle)),
                    ],
                  ]),
                  const SizedBox(height: 4),
                  Text(notification.body,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(160)),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(timeAgo(notification.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(110), fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _typeColor(NotificationType t) {
    switch (t) {
      case NotificationType.taskAssigned: return Colors.blue;
      case NotificationType.taskUpdated: return Colors.green;
      case NotificationType.taskDeadline: return Colors.orange;
      case NotificationType.lowStock: return Colors.red;
      case NotificationType.vehicleAlert: return Colors.purple;
      case NotificationType.info: return Colors.grey;
    }
  }

  IconData _typeIcon(NotificationType t) {
    switch (t) {
      case NotificationType.taskAssigned: return Icons.assignment_ind_rounded;
      case NotificationType.taskUpdated: return Icons.task_alt_rounded;
      case NotificationType.taskDeadline: return Icons.alarm_rounded;
      case NotificationType.lowStock: return Icons.warning_amber_rounded;
      case NotificationType.vehicleAlert: return Icons.local_shipping_rounded;
      case NotificationType.info: return Icons.info_outline_rounded;
    }
  }
}
