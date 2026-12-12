import 'package:flutter/material.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/priority_badge.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Shared task card used in both admin and worker views.
class TaskCard extends StatelessWidget {
  final Task task;
  final String? workerName;
  final VoidCallback? onTap;
  final VoidCallback? onStart;
  final VoidCallback? onComplete;
  final VoidCallback? onDelete;

  const TaskCard({
    super.key,
    required this.task,
    this.workerName,
    this.onTap,
    this.onStart,
    this.onComplete,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOverdue = task.isOverdue;

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      onTap: onTap,
      borderColor:
          isOverdue ? WareSphereColors.error.withAlpha(160) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _TypeChip(type: task.type),
              const SizedBox(width: 8),
              PriorityBadge(priority: task.priority, compact: true),
              const Spacer(),
              TaskStatusChip(status: task.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            task.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (task.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              task.description,
              style: theme.textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          if (task.status != TaskStatus.pending)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Progress', style: theme.textTheme.bodySmall),
                    Text(
                      '${task.progressPercent}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: task.status == TaskStatus.completed
                            ? WareSphereColors.success
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 7,
                    value: task.progressPercent / 100,
                    backgroundColor: theme.brightness == Brightness.dark
                        ? WareSphereColors.darkElevatedCard
                        : WareSphereColors.subtleFillLight,
                    color: task.status == TaskStatus.completed
                        ? WareSphereColors.success
                        : WareSphereColors.mustard,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 14,
                color: isOverdue
                    ? WareSphereColors.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                formatDateTime(task.dueDate),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isOverdue ? WareSphereColors.error : null,
                  fontWeight: isOverdue ? FontWeight.w600 : null,
                ),
              ),
              if (workerName != null) ...[
                const SizedBox(width: 10),
                Icon(
                  Icons.person_outline_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    workerName!,
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ] else
                const Spacer(),
              if (task.comments.isNotEmpty) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 3),
                Text(
                  '${task.comments.length}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
          if (onStart != null || onComplete != null || onDelete != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onDelete != null)
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: WareSphereColors.error,
                    iconSize: 20,
                    visualDensity: VisualDensity.compact,
                  ),
                if (onStart != null && task.status == TaskStatus.pending)
                  FilledButton.tonal(
                    onPressed: onStart,
                    style: FilledButton.styleFrom(
                      backgroundColor: WareSphereColors.softMustard,
                      foregroundColor: WareSphereColors.charcoal,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Start'),
                  ),
                if (onComplete != null && task.status == TaskStatus.inProgress)
                  FilledButton(
                    onPressed: onComplete,
                    style: FilledButton.styleFrom(
                      backgroundColor: WareSphereColors.success,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Complete'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final TaskType type;
  const _TypeChip({required this.type});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? WareSphereColors.darkElevatedCard
            : WareSphereColors.subtleFillLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        enumLabel(type.name).toUpperCase(),
        style: TextStyle(
          color: isDark
              ? WareSphereColors.primaryTextDark
              : WareSphereColors.charcoal,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
