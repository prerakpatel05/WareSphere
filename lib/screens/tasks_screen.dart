import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/empty_state.dart';

/// Admin Task Management screen â€” full CRUD, filter, search, assign.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TaskProvider>().loadTasks();
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProv = context.watch<TaskProvider>();
    final auth = context.read<AuthProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Task Management'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(90),
          child: Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search tasks...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              taskProv.setSearchQuery('');
                            })
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                  ),
                  onChanged: taskProv.setSearchQuery,
                ),
              ),
              TabBar(
                controller: _tabCtrl,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'All (${taskProv.allTasks.length})'),
                  Tab(text: 'Pending (${taskProv.pendingCount})'),
                  Tab(text: 'In Progress (${taskProv.inProgressCount})'),
                  Tab(text: 'Completed (${taskProv.completedCount})'),
                ],
                onTap: (i) {
                  final statuses = [null, TaskStatus.pending, TaskStatus.inProgress, TaskStatus.completed];
                  taskProv.setFilterStatus(statuses[i]);
                },
              ),
            ],
          ),
        ),
      ),
      body: taskProv.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: taskProv.loadTasks,
              child: taskProv.tasks.isEmpty
                  ? EmptyState(
                      icon: Icons.task_alt_rounded,
                      title: 'No Tasks Found',
                      subtitle: 'Create your first task using the + button',
                      action: FilledButton.icon(
                        onPressed: () => _showCreateTaskDialog(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Create Task'),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: taskProv.tasks.length,
                      itemBuilder: (ctx, i) {
                        final task = taskProv.tasks[i];
                        final worker = context
                            .read<WorkerProvider>()
                            .findById(task.assignedWorkerId);
                        return TaskCard(
                          task: task,
                          workerName: worker?.name,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TaskDetailScreen(taskId: task.id),
                              ),
                            );
                          },
                          onDelete: () => _confirmDelete(context, task.id, task.title, auth),
                        );
                      },
                    ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateTaskDialog(context),
        icon: const Icon(Icons.add_task_rounded),
        label: const Text('New Task'),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, String taskId, String title, AuthProvider auth) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Task'),
        content: Text('Delete "$title"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<TaskProvider>().deleteTask(
            taskId,
            actorId: auth.currentUser?.id,
            actorName: auth.currentUser?.name,
          );
    }
  }

  Future<void> _showCreateTaskDialog(BuildContext context) async {
    final workers = context.read<WorkerProvider>().workers;
    final auth = context.read<AuthProvider>();
    final taskProv = context.read<TaskProvider>();

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    TaskPriority priority = TaskPriority.medium;
    TaskType type = TaskType.pick;
    Worker? assignedWorker = workers.isNotEmpty ? workers.first : null;
    DateTime dueDate = DateTime.now().add(const Duration(hours: 4));

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 24, left: 24, right: 24,
          ),
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey.withAlpha(80), borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Create New Task', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),

                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(labelText: 'Task Title *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: 'Description', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                ),
                const SizedBox(height: 12),

                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<TaskPriority>(
                      value: priority,
                      decoration: InputDecoration(labelText: 'Priority', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                      items: TaskPriority.values.map((p) => DropdownMenuItem(value: p, child: Text(enumLabel(p.name)))).toList(),
                      onChanged: (v) => setModalState(() => priority = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TaskType>(
                      value: type,
                      decoration: InputDecoration(labelText: 'Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                      items: TaskType.values.map((t) => DropdownMenuItem(value: t, child: Text(enumLabel(t.name)))).toList(),
                      onChanged: (v) => setModalState(() => type = v!),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),

                if (workers.isNotEmpty)
                  DropdownButtonFormField<Worker>(
                    value: assignedWorker,
                    decoration: InputDecoration(labelText: 'Assign To', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                    items: workers.map((w) => DropdownMenuItem(value: w, child: Text(w.name))).toList(),
                    onChanged: (v) => setModalState(() => assignedWorker = v!),
                  ),
                const SizedBox(height: 12),

                // Due date
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_rounded),
                  title: Text('Due: ${formatDateTime(dueDate)}'),
                  trailing: TextButton(
                    onPressed: () async {
                      final picked = await showDateTimePicker(ctx, dueDate);
                      if (picked != null) setModalState(() => dueDate = picked);
                    },
                    child: const Text('Change'),
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty || assignedWorker == null) return;
                      final task = Task(
                        id: generateId(),
                        title: titleCtrl.text.trim(),
                        description: descCtrl.text.trim(),
                        type: type,
                        priority: priority,
                        assignedWorkerId: assignedWorker!.id,
                        assignedWorkerIds: [assignedWorker!.id],
                        dueDate: dueDate,
                        createdAt: DateTime.now(),
                        createdByUserId: auth.currentUser?.id,
                      );
                      await taskProv.createTask(task, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    child: const Text('Create Task', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
  }
}

/// Helper: combined date+time picker
Future<DateTime?> showDateTimePicker(BuildContext context, DateTime initial) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
