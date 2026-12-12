import 'package:flutter/material.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';

/// Color-coded priority badge chip.
class PriorityBadge extends StatelessWidget {
  final TaskPriority priority;
  final bool compact;

  const PriorityBadge({
    super.key,
    required this.priority,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 6 : 8,
            height: compact ? 6 : 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            compact ? priority.name[0].toUpperCase() : enumLabel(priority.name),
            style: TextStyle(
              color: color,
              fontSize: compact ? 10 : 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Color _color() {
    switch (priority) {
      case TaskPriority.low:
        return WareSphereColors.success;
      case TaskPriority.medium:
        return WareSphereColors.mustardHover;
      case TaskPriority.high:
        return WareSphereColors.warning;
      case TaskPriority.urgent:
        return WareSphereColors.error;
    }
  }
}

/// Status chip for a task.
class TaskStatusChip extends StatelessWidget {
  final TaskStatus status;

  const TaskStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        enumLabel(status.name),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Color _color() {
    switch (status) {
      case TaskStatus.pending:
        return WareSphereColors.mustardHover;
      case TaskStatus.inProgress:
        return WareSphereColors.info;
      case TaskStatus.completed:
        return WareSphereColors.success;
      case TaskStatus.cancelled:
        return WareSphereColors.secondaryText;
    }
  }
}
