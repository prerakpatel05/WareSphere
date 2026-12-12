import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/empty_state.dart';

/// Admin Task Management screen — full CRUD, filter, search, assign.
class TasksScreen extends StatefulWidget {
  final String? filterWorkerId;
  final String? filterWorkerName;
  final bool openCreateOnLaunch;
  final bool filterDueToday;
  final bool filterOverdue;

  const TasksScreen({
    super.key,
    this.filterWorkerId,
    this.filterWorkerName,
    this.openCreateOnLaunch = false,
    this.filterDueToday = false,
    this.filterOverdue = false,
  });

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  late bool _onlyDueToday;
  late bool _onlyOverdue;

  @override
  void initState() {
    super.initState();
    _onlyDueToday = widget.filterDueToday;
    _onlyOverdue = widget.filterOverdue;
    _tabCtrl = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final taskProv = context.read<TaskProvider>();
      if (_onlyDueToday || _onlyOverdue) {
        taskProv.setFilterStatus(null);
      }
      taskProv.loadTasks();
      if (widget.openCreateOnLaunch) {
        _showCreateTaskDialog(context);
      }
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
    final workerFilter = widget.filterWorkerId;

    bool matchesWorker(Task t) =>
        workerFilter == null ||
        t.assignedWorkerIds.contains(workerFilter) ||
        t.assignedWorkerId == workerFilter;

    final scopedAll = taskProv.allTasks.where(matchesWorker).toList();
    final now = DateTime.now();
    final scopedFiltered = taskProv.tasks.where((t) {
      if (!matchesWorker(t)) return false;
      if (_onlyOverdue && !t.isOverdue) return false;
      if (_onlyDueToday && !t.isDueOn(now)) return false;
      return true;
    }).toList();
    final scopedPending = scopedAll.where((t) => t.status == TaskStatus.pending).length;
    final scopedInProgress = scopedAll.where((t) => t.status == TaskStatus.inProgress).length;
    final scopedCompleted = scopedAll.where((t) => t.status == TaskStatus.completed).length;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          widget.filterWorkerName != null
              ? '${widget.filterWorkerName} Tasks'
              : (workerFilter != null ? 'Worker Tasks' : 'Task Management'),
        ),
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
                indicatorColor: WareSphereColors.mustard,
                labelColor: theme.colorScheme.onSurface,
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                tabs: [
                  Tab(text: 'All (${scopedAll.length})'),
                  Tab(text: 'Pending ($scopedPending)'),
                  Tab(text: 'In Progress ($scopedInProgress)'),
                  Tab(text: 'Completed ($scopedCompleted)'),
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
          : Column(
              children: [
                if (_onlyOverdue || _onlyDueToday)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        avatar: Icon(
                          _onlyOverdue
                              ? Icons.schedule_rounded
                              : Icons.today_rounded,
                          size: 16,
                          color: _onlyOverdue
                              ? WareSphereColors.error
                              : WareSphereColors.charcoal,
                        ),
                        label: Text(
                          _onlyOverdue ? 'Overdue Tasks' : 'Due Today',
                        ),
                        onDeleted: () => setState(() {
                          _onlyOverdue = false;
                          _onlyDueToday = false;
                        }),
                      ),
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: taskProv.loadTasks,
                    child: scopedFiltered.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                child: EmptyState(
                                  icon: Icons.task_alt_rounded,
                                  title: 'No Tasks Found',
                                  subtitle: workerFilter != null
                                      ? 'No tasks assigned to ${widget.filterWorkerName ?? 'this worker'}'
                                      : (_onlyOverdue
                                          ? 'No overdue tasks right now'
                                          : (_onlyDueToday
                                              ? 'No tasks due today'
                                              : 'Create your first task using the + button')),
                                  action: FilledButton.icon(
                                    onPressed: () => _showCreateTaskDialog(context),
                                    icon: const Icon(Icons.add),
                                    label: const Text('Create Task'),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: scopedFiltered.length,
                            itemBuilder: (ctx, i) {
                              final task = scopedFiltered[i];
                              final workerName = taskProv.assigneeNameFor(
                                task,
                                fallbackName: context
                                    .read<WorkerProvider>()
                                    .findById(task.assignedWorkerId)
                                    ?.name,
                              );
                              return TaskCard(
                                task: task,
                                workerName: workerName,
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
                ),
              ],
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
    final auth = context.read<AuthProvider>();
    final taskProv = context.read<TaskProvider>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreateTaskSheet(
        auth: auth,
        taskProv: taskProv,
        initialWorkerId: widget.filterWorkerId,
      ),
    );
  }
}

class _CreateTaskSheet extends StatefulWidget {
  final AuthProvider auth;
  final TaskProvider taskProv;
  final String? initialWorkerId;

  const _CreateTaskSheet({
    required this.auth,
    required this.taskProv,
    this.initialWorkerId,
  });

  @override
  State<_CreateTaskSheet> createState() => _CreateTaskSheetState();
}

class _CreateTaskSheetState extends State<_CreateTaskSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;

  TaskPriority _priority = TaskPriority.medium;
  TaskType _type = TaskType.pick;
  User? _assignedWorker;
  late DateTime _dueDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _dueDate = DateTime.now().add(const Duration(hours: 4));

    final workers = widget.taskProv.assignableWorkers;
    _assignedWorker = widget.initialWorkerId != null
        ? (workers.where((w) => w.id == widget.initialWorkerId).firstOrNull ??
            (workers.isNotEmpty ? workers.first : null))
        : (workers.isNotEmpty ? workers.first : null);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    if (_isSaving) return;
    final picked = await showDateTimePicker(context, _dueDate);
    if (!mounted || picked == null) return;
    setState(() => _dueDate = picked);
  }

  Future<void> _submit() async {
    if (_isSaving || _assignedWorker == null) return;

    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a task title.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final task = Task(
      id: generateId(),
      title: title,
      description: _descCtrl.text.trim(),
      type: _type,
      priority: _priority,
      assignedWorkerId: _assignedWorker!.id,
      assignedWorkerIds: [_assignedWorker!.id],
      dueDate: _dueDate,
      createdAt: DateTime.now(),
      createdByUserId: widget.auth.currentUser?.id,
    );

    try {
      await widget.taskProv.createTask(
        task,
        actorId: widget.auth.currentUser?.id,
        actorName: widget.auth.currentUser?.name,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create task: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workers = widget.taskProv.assignableWorkers;
    final selectedWorker = _assignedWorker != null &&
            workers.any((w) => w.id == _assignedWorker!.id)
        ? workers.firstWhere((w) => w.id == _assignedWorker!.id)
        : (workers.isNotEmpty ? workers.first : null);

    final priorityField = DropdownButtonFormField<TaskPriority>(
      value: _priority,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Priority',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      selectedItemBuilder: (_) => TaskPriority.values
          .map(
            (p) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                enumLabel(p.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      items: TaskPriority.values
          .map(
            (p) => DropdownMenuItem(
              value: p,
              child: Text(
                enumLabel(p.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: _isSaving
          ? null
          : (v) {
              if (v != null) setState(() => _priority = v);
            },
    );

    final typeField = DropdownButtonFormField<TaskType>(
      value: _type,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Type',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      selectedItemBuilder: (_) => TaskType.values
          .map(
            (t) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                enumLabel(t.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      items: TaskType.values
          .map(
            (t) => DropdownMenuItem(
              value: t,
              child: Text(
                enumLabel(t.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: _isSaving
          ? null
          : (v) {
              if (v != null) setState(() => _type = v);
            },
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
          top: 24,
          left: 24,
          right: 24,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(80),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Create New Task',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Cancel',
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleCtrl,
                enabled: !_isSaving,
                decoration: InputDecoration(
                  labelText: 'Task Title *',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                enabled: !_isSaving,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 340) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        priorityField,
                        const SizedBox(height: 12),
                        typeField,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: priorityField),
                      const SizedBox(width: 12),
                      Expanded(child: typeField),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              if (workers.isNotEmpty)
                DropdownButtonFormField<User>(
                  value: selectedWorker,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Assign To',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  selectedItemBuilder: (_) => workers
                      .map(
                        (w) => Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            '${w.name} (${w.email})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  items: workers
                      .map(
                        (w) => DropdownMenuItem(
                          value: w,
                          child: Text(
                            '${w.name} (${w.email})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (v) => setState(() => _assignedWorker = v),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer.withAlpha(120),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'No active workers found in Firestore (users with role "worker" and isActive: true).',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded),
                title: Text('Due: ${formatDateTime(_dueDate)}'),
                trailing: TextButton(
                  onPressed: _isSaving ? null : _pickDueDate,
                  child: const Text('Change'),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (selectedWorker == null || _isSaving) ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Create Task', style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Helper: combined date+time picker
Future<DateTime?> showDateTimePicker(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  final firstDate = DateTime(now.year, now.month, now.day);
  final lastDate = firstDate.add(const Duration(days: 365));
  final clampedInitial = initial.isBefore(firstDate)
      ? firstDate
      : (initial.isAfter(lastDate) ? lastDate : initial);

  final date = await showDatePicker(
    context: context,
    initialDate: clampedInitial,
    firstDate: firstDate,
    lastDate: lastDate,
  );
  if (date == null) return null;
  if (!context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
