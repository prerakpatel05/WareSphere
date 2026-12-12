import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// In-app notifications / Worker alert page.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifProv = context.watch<NotificationProvider>();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifProv.unreadCount > 0)
            TextButton(
              onPressed: notifProv.markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: SafeArea(
        child: notifProv.isLoading && notifProv.notifications.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  WmsSkeletonBox(height: 82, radius: 16),
                  SizedBox(height: 10),
                  WmsSkeletonBox(height: 82, radius: 16),
                  SizedBox(height: 10),
                  WmsSkeletonBox(height: 82, radius: 16),
                ],
              )
            : notifProv.notifications.isEmpty
                ? const EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications yet',
                    subtitle: "You're all caught up!",
                  )
                : RefreshIndicator(
                    onRefresh: notifProv.refresh,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: notifProv.notifications.length,
                      itemBuilder: (ctx, i) {
                        final n = notifProv.notifications[i];
                        return _NotificationTile(
                          notification: n,
                          onTap: () async {
                            await notifProv.markRead(n.id);
                            if (!ctx.mounted) return;
                            final taskId = n.taskId ?? n.relatedEntityId;
                            if (n.relatedEntityType == 'task' &&
                                taskId != null) {
                              TaskProvider? taskProv;
                              try {
                                taskProv = ctx.read<TaskProvider>();
                              } catch (_) {}
                              if (taskProv != null &&
                                  taskProv.allTasks
                                      .any((t) => t.id == taskId)) {
                                Navigator.push(
                                  ctx,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        TaskDetailScreen(taskId: taskId),
                                  ),
                                );
                              }
                            }
                          },
                        );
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

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: isUnread ? WareSphereColors.mustard.withAlpha(140) : null,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withAlpha(24),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_typeIcon(notification.type), color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight:
                              isUnread ? FontWeight.w700 : FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isUnread) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: WareSphereColors.mustard,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  notification.body,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Text(
                  timeAgo(notification.createdAt),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _typeColor(NotificationType t) {
    switch (t) {
      case NotificationType.taskAssigned:
        return WareSphereColors.info;
      case NotificationType.taskUpdated:
        return WareSphereColors.success;
      case NotificationType.taskDeadline:
        return WareSphereColors.mustardHover;
      case NotificationType.lowStock:
        return WareSphereColors.error;
      case NotificationType.vehicleAlert:
        return WareSphereColors.charcoal;
      case NotificationType.info:
        return WareSphereColors.secondaryText;
    }
  }

  IconData _typeIcon(NotificationType t) {
    switch (t) {
      case NotificationType.taskAssigned:
        return Icons.assignment_ind_rounded;
      case NotificationType.taskUpdated:
        return Icons.task_alt_rounded;
      case NotificationType.taskDeadline:
        return Icons.alarm_rounded;
      case NotificationType.lowStock:
        return Icons.warning_amber_rounded;
      case NotificationType.vehicleAlert:
        return Icons.local_shipping_rounded;
      case NotificationType.info:
        return Icons.info_outline_rounded;
    }
  }
}
