import 'package:flutter/material.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/priority_badge.dart';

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

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isOverdue
                ? theme.colorScheme.error.withAlpha(180)
                : theme.colorScheme.outline.withAlpha(40),
            width: isOverdue ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.shadow.withAlpha(15),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: type chip + priority + status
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

            // Title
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
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withAlpha(160),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            const SizedBox(height: 10),

            // Progress bar
            if (task.status != TaskStatus.pending)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Progress',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withAlpha(150),
                        ),
                      ),
                      Text(
                        '${task.progressPercent}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: task.progressPercent / 100,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    color: task.status == TaskStatus.completed
                        ? Colors.green
                        : theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 10),
                ],
              ),

            // Footer row: due date + assignee + actions
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: isOverdue
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurface.withAlpha(130),
                ),
                const SizedBox(width: 4),
                Text(
                  formatDateTime(task.dueDate),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isOverdue
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurface.withAlpha(150),
                    fontWeight: isOverdue ? FontWeight.w600 : null,
                  ),
                ),
                if (workerName != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: theme.colorScheme.onSurface.withAlpha(130),
                  ),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      workerName!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withAlpha(150),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const Spacer(),
                // Comment count
                if (task.comments.isNotEmpty)
                  Row(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: theme.colorScheme.onSurface.withAlpha(130),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${task.comments.length}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withAlpha(150),
                        ),
                      ),
                    ],
                  ),
              ],
            ),

            // Action buttons (worker view)
            if (onStart != null || onComplete != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onDelete != null)
                    IconButton(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      color: theme.colorScheme.error,
                      iconSize: 20,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (onStart != null && task.status == TaskStatus.pending)
                    FilledButton.tonal(
                      onPressed: onStart,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Text('Start'),
                    ),
                  if (onComplete != null &&
                      task.status == TaskStatus.inProgress)
                    FilledButton(
                      onPressed: onComplete,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Text('Complete'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final TaskType type;
  const _TypeChip({required this.type});

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        enumLabel(type.name).toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Color _color() {
    switch (type) {
      case TaskType.pick:
        return Colors.blue;
      case TaskType.pack:
        return Colors.teal;
      case TaskType.load:
        return Colors.orange;
      case TaskType.unload:
        return Colors.purple;
      case TaskType.audit:
        return Colors.red;
      case TaskType.maintenance:
        return Colors.brown;
      case TaskType.cleaning:
        return Colors.cyan;
    }
  }
}
