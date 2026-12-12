import 'package:flutter/material.dart';

/// Icon button with an unread count badge overlay.
class NotificationBadge extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  final Color? iconColor;
  final IconData icon;
  final String tooltip;

  const NotificationBadge({
    super.key,
    required this.count,
    required this.onTap,
    this.iconColor,
    this.icon = Icons.notifications_outlined,
    this.tooltip = 'Notifications',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: Icon(icon),
          color: iconColor,
          tooltip: tooltip,
          onPressed: onTap,
        ),
        if (count > 0)
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface,
                    width: 1.5,
                  ),
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 14),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
