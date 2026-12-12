import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/priority_badge.dart';

/// Task detail screen with full info, progress control, and chat-style comments.
class TaskDetailScreen extends StatefulWidget {
  final String taskId;
  const TaskDetailScreen({super.key, required this.taskId});
  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _commentCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  late final Stream<List<TaskComment>> _commentsStream;
  bool _sending = false;
  double? _draftProgress;

  @override
  void initState() {
    super.initState();
    _commentsStream = context.read<TaskProvider>().watchComments(widget.taskId);
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _showReassignDialog(
    BuildContext context,
    Task task,
    TaskProvider taskProv,
    User? actor,
  ) async {
    final workers = taskProv.assignableWorkers;
    if (workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active workers found in Firestore.')),
      );
      return;
    }
    var selected = workers.where((w) => w.id == task.assignedWorkerId).firstOrNull ??
        workers.first;

    final confirmed = await showDialog<User>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Reassign Task'),
          content: DropdownButtonFormField<User>(
            value: selected,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Assign to Worker',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            items: workers
                .map((w) => DropdownMenuItem(
                      value: w,
                      child: Text('${w.name} (${w.displayContact})', overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              if (v != null) setDialogState(() => selected = v);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == null || !mounted) return;
    try {
      await taskProv.updateTask(
        task.copyWith(
          assignedWorkerId: confirmed.id,
          assignedWorkerIds: [confirmed.id],
        ),
        actorId: actor?.id,
        actorName: actor?.name,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not reassign task: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;
    if (user == null) return;
    setState(() => _sending = true);
    final comment = TaskComment(
      id: generateId(),
      authorId: user.id,
      authorName: user.name,
      message: text,
      createdAt: DateTime.now(),
    );
    try {
      await context.read<TaskProvider>().addComment(widget.taskId, comment);
      if (!mounted) return;
      _commentCtrl.clear();
      FocusScope.of(context).unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send comment: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final workerProv = context.watch<WorkerProvider>();

    Task? task;
    try {
      task = taskProv.allTasks.firstWhere((t) => t.id == widget.taskId);
    } catch (_) {
      return Scaffold(
        appBar: AppBar(title: const Text('Task Detail')),
        body: const Center(child: Text('Task not found')),
      );
    }

    final isAdmin = auth.isAdmin;
    final currentUser = auth.currentUser;
    final assigneeDisplay = taskProv.assigneeNameFor(
          task,
          fallbackName: workerProv.findById(task.assignedWorkerId)?.name,
        ) ??
        (task.assignedWorkerIds.contains(currentUser?.id)
            ? currentUser?.name
            : null) ??
        'Unassigned';
    final displayProgress = _draftProgress?.round() ?? task.progressPercent;

    return GestureDetector(
      // FIX: Tap anywhere outside TextField to dismiss keyboard
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
        title: const Text('Task Detail'),
        actions: [
          if (isAdmin)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'reassign') {
                  await _showReassignDialog(context, task!, taskProv, currentUser);
                } else if (v == 'delete') {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Task'),
                      content: const Text('This cannot be undone.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true && mounted) {
                    await taskProv.deleteTask(task!.id, actorId: currentUser?.id, actorName: currentUser?.name);
                    if (mounted) Navigator.pop(context);
                  }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'reassign', child: Row(children: [Icon(Icons.person_add_alt_1_outlined), SizedBox(width: 8), Text('Reassign Worker')])),
                const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, color: Colors.red), SizedBox(width: 8), Text('Delete Task', style: TextStyle(color: Colors.red))])),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // Task info
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header badges
                  Row(children: [
                    PriorityBadge(priority: task.priority),
                    const SizedBox(width: 8),
                    TaskStatusChip(status: task.status),
                  ]),
                  const SizedBox(height: 12),
                  Text(task.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (task.description.isNotEmpty)
                    Text(task.description, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withAlpha(170))),

                  const SizedBox(height: 20),

                  // Details grid
                  _DetailCard(children: [
                    _DetailRow(icon: Icons.person_outline_rounded, label: 'Assigned To', value: assigneeDisplay),
                    _DetailRow(icon: Icons.schedule_rounded, label: 'Due Date', value: formatDateTime(task.dueDate)),
                    _DetailRow(icon: Icons.calendar_month_outlined, label: 'Created', value: formatDateTime(task.createdAt)),
                    if (task.updatedAt != null)
                      _DetailRow(icon: Icons.update_rounded, label: 'Last Updated', value: formatDateTime(task.updatedAt!)),
                    if (task.completedDate != null)
                      _DetailRow(icon: Icons.check_circle_outline_rounded, label: 'Completed', value: formatDateTime(task.completedDate!)),
                  ]),

                  const SizedBox(height: 16),

                  // Progress
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('Progress', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text('$displayProgress%', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: displayProgress / 100,
                          minHeight: 10,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          color: task.status == TaskStatus.completed ? Colors.green : theme.colorScheme.primary,
                        ),
                      ),
                      // Progress slider for assigned worker
                      if (!isAdmin && task.assignedWorkerIds.contains(currentUser?.id) && task.status == TaskStatus.inProgress)
                        Slider(
                          value: displayProgress.toDouble().clamp(0, 100),
                          min: 0, max: 100, divisions: 20,
                          label: '$displayProgress%',
                          onChanged: (v) => setState(() => _draftProgress = v),
                          onChangeEnd: (v) async {
                            await taskProv.updateTaskProgress(
                              task!.id,
                              v.round(),
                              actorId: currentUser?.id,
                              actorName: currentUser?.name,
                            );
                            if (mounted) {
                              setState(() => _draftProgress = null);
                            }
                          },
                        ),
                    ],
                  ),

                  // Status action buttons
                  if (task.status != TaskStatus.completed && task.status != TaskStatus.cancelled) ...[
                    const SizedBox(height: 16),
                    Row(children: [
                      if (task.status == TaskStatus.pending && (isAdmin || task.assignedWorkerIds.contains(currentUser?.id)))
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: () => taskProv.updateTaskStatus(task!.id, TaskStatus.inProgress, actorId: currentUser?.id, actorName: currentUser?.name),
                            child: const Text('Start Task'),
                          ),
                        ),
                      if (task.status == TaskStatus.inProgress && (isAdmin || task.assignedWorkerIds.contains(currentUser?.id))) ...[
                        Expanded(
                          child: FilledButton(
                            onPressed: () => taskProv.updateTaskStatus(task!.id, TaskStatus.completed, actorId: currentUser?.id, actorName: currentUser?.name),
                            style: FilledButton.styleFrom(backgroundColor: Colors.green),
                            child: const Text('Mark Complete'),
                          ),
                        ),
                      ],
                    ]),
                  ],

                  const SizedBox(height: 24),

                  // Comments / Chat (streamed from tasks/{taskId}/comments)
                  StreamBuilder<List<TaskComment>>(
                    stream: _commentsStream,
                    builder: (context, snapshot) {
                      final comments = snapshot.data ?? const <TaskComment>[];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Comments (${comments.length})', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 12),
                          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData)
                            const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                          else if (comments.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(color: theme.colorScheme.surfaceVariant.withAlpha(60), borderRadius: BorderRadius.circular(12)),
                              child: Center(child: Text('No comments yet — start the conversation!', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)), textAlign: TextAlign.center)),
                            )
                          else
                            ...comments.map((c) {
                              final isMe = c.authorId == currentUser?.id;
                              return Align(
                                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isMe ? theme.colorScheme.primary : theme.colorScheme.surfaceVariant,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(16),
                                      topRight: const Radius.circular(16),
                                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                                      bottomRight: Radius.circular(isMe ? 4 : 16),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                    children: [
                                      if (!isMe)
                                        Text(c.authorName, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isMe ? Colors.white.withAlpha(200) : theme.colorScheme.primary)),
                                      const SizedBox(height: 2),
                                      Text(c.message, style: TextStyle(color: isMe ? Colors.white : theme.colorScheme.onSurface, fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Text(timeAgo(c.createdAt), style: TextStyle(fontSize: 10, color: isMe ? Colors.white.withAlpha(160) : theme.colorScheme.onSurface.withAlpha(120))),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Comment input
          Container(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.of(context).viewInsets.bottom + 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              boxShadow: [BoxShadow(color: theme.colorScheme.shadow.withAlpha(20), blurRadius: 8, offset: const Offset(0, -2))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentCtrl,
                    decoration: InputDecoration(
                      hintText: 'Add a comment...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _sendComment(),
                  // FIX: textInputAction.send keeps keyboard from re-focusing
                  textInputAction: TextInputAction.send,
                  ),
                ),
                const SizedBox(width: 8),
                _sending
                    ? const SizedBox(width: 40, height: 40, child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton.filled(
                        onPressed: _sendComment,
                        icon: const Icon(Icons.send_rounded),
                      ),
              ],
            ),
          ),
        ],
      ),     // closes Scaffold body
    ),       // closes Scaffold (child of GestureDetector)
    );       // closes GestureDetector
  }
}

class _DetailCard extends StatelessWidget {
  final List<Widget> children;
  const _DetailCard({required this.children});
  @override
  Widget build(BuildContext context) => Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(children: children),
      );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _DetailRow({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary, size: 20),
      title: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
      subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }
}
