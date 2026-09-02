import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/empty_state.dart';

/// Admin employee monitoring screen â€” per-employee task view & stats.
class EmployeeMonitorScreen extends StatelessWidget {
  const EmployeeMonitorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workerProv = context.watch<WorkerProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('Employee Monitor')),
      body: workerProv.isLoading
          ? const Center(child: CircularProgressIndicator())
          : workerProv.workers.isEmpty
              ? const EmptyState(icon: Icons.people_outline_rounded, title: 'No Employees Found')
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: workerProv.workers.length,
                  itemBuilder: (ctx, i) {
                    final worker = workerProv.workers[i];
                    return _EmployeeCard(worker: worker);
                  },
                ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final Worker worker;
  const _EmployeeCard({required this.worker});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProv = context.watch<TaskProvider>();
    final workerTasks = taskProv.getTasksForWorker(worker.id);
    final completedCount = workerTasks.where((t) => t.status == TaskStatus.completed).length;
    final completionRate = workerTasks.isEmpty ? 0.0 : completedCount / workerTasks.length;

    final statusColor = _statusColor(worker.status);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(initials(worker.name), style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimaryContainer)),
            ),
            Positioned(
              bottom: 0, right: 0,
              child: Container(
                width: 12, height: 12,
                decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle, border: Border.all(color: theme.colorScheme.surface, width: 2)),
              ),
            ),
          ],
        ),
        title: Text(worker.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${enumLabel(worker.role.name)} â€¢ ${enumLabel(worker.status.name)}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: completionRate,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(4),
                  minHeight: 6,
                ),
              ),
              const SizedBox(width: 8),
              Text('${(completionRate * 100).toStringAsFixed(0)}%', style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.green)),
            ]),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                Text(worker.performanceRating.toStringAsFixed(1), style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            Text('${workerTasks.length} tasks', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
          ],
        ),
        children: [
          // Task stats row
          Row(
            children: [
              _MiniStat(label: 'Total', value: '${workerTasks.length}', color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              _MiniStat(label: 'Done', value: '$completedCount', color: Colors.green),
              const SizedBox(width: 8),
              _MiniStat(label: 'Overdue', value: '${workerTasks.where((t) => t.isOverdue).length}', color: theme.colorScheme.error),
            ],
          ),
          const SizedBox(height: 12),

          if (workerTasks.isEmpty)
            const Text('No tasks assigned', style: TextStyle(color: Colors.grey))
          else
            ...workerTasks.take(3).map((t) => TaskCard(
                  task: t,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: t.id))),
                )),

          if (workerTasks.length > 3)
            TextButton(
              onPressed: () {}, // Could navigate to filtered tasks screen
              child: Text('View all ${workerTasks.length} tasks â†’'),
            ),
        ],
      ),
    );
  }

  Color _statusColor(WorkerStatus s) {
    switch (s) {
      case WorkerStatus.available: return Colors.green;
      case WorkerStatus.busy: return Colors.orange;
      case WorkerStatus.onBreak: return Colors.blue;
      case WorkerStatus.offDuty: return Colors.grey;
    }
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withAlpha(60))),
        child: Column(children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withAlpha(160))),
        ]),
      ),
    );
  }
}
