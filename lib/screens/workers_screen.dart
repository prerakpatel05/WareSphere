import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/utils/helpers.dart';

class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});
  @override
  State<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends State<WorkersScreen> {
  WorkerStatus? _filterStatus;
  WorkerRole? _filterRole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) =>
        context.read<WorkerProvider>().loadWorkers());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workerProv = context.watch<WorkerProvider>();
    final auth = context.read<AuthProvider>();
    var workers = workerProv.workers;
    if (_filterStatus != null) {
      workers = workers.where((w) => w.status == _filterStatus).toList();
    }
    if (_filterRole != null) {
      workers = workers.where((w) => w.role == _filterRole).toList();
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Worker Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => workerProv.loadWorkers(),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_rounded),
            tooltip: 'Add Worker',
            onPressed: () => _showAddWorkerSheet(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(children: [
                _FChip(label: 'All', selected: _filterStatus == null && _filterRole == null, onTap: () => setState(() { _filterStatus = null; _filterRole = null; })),
                const SizedBox(width: 8),
                _FChip(label: 'Available', selected: _filterStatus == WorkerStatus.available, color: Colors.green, onTap: () => setState(() { _filterStatus = WorkerStatus.available; _filterRole = null; })),
                const SizedBox(width: 8),
                _FChip(label: 'Busy', selected: _filterStatus == WorkerStatus.busy, color: Colors.orange, onTap: () => setState(() { _filterStatus = WorkerStatus.busy; _filterRole = null; })),
                const SizedBox(width: 8),
                _FChip(label: 'Supervisors', selected: _filterRole == WorkerRole.supervisor, color: theme.colorScheme.primary, onTap: () => setState(() { _filterRole = WorkerRole.supervisor; _filterStatus = null; })),
              ]),
            ),
            // Stats row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(children: [
                _MiniStat('Total', '${workerProv.workers.length}', theme.colorScheme.primary),
                const SizedBox(width: 10),
                _MiniStat('Available', '${workerProv.availableCount}', Colors.green),
                const SizedBox(width: 10),
                _MiniStat('Busy', '${workerProv.busyCount}', Colors.orange),
              ]),
            ),
            Expanded(
              child: workerProv.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : workers.isEmpty
                      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.people_outline_rounded, size: 64, color: theme.colorScheme.onSurface.withAlpha(60)),
                          const SizedBox(height: 12),
                          Text('No workers found', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          TextButton.icon(onPressed: () => _showAddWorkerSheet(context), icon: const Icon(Icons.add), label: const Text('Add Worker')),
                        ]))
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: workers.length,
                          itemBuilder: (ctx, i) => _WorkerCard(
                            worker: workers[i],
                            allWorkers: workerProv.workers,
                            isAdmin: auth.isAdmin,
                            onDelete: auth.isAdmin ? () => _confirmDelete(context, workers[i], workerProv) : null,
                            onMessage: () {
                              final adminId = auth.currentUser?.id ?? '';
                              final localWorker = workers[i];
                              final partners = context.read<ChatProvider>().partners;
                              final matched = partners.where((u) =>
                                  u.id == localWorker.id ||
                                  u.email.toLowerCase() == localWorker.email.toLowerCase()).firstOrNull;
                              if (adminId.isEmpty || matched == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('No active Firebase chat account linked to ${localWorker.name}.'),
                                  ),
                                );
                                return;
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                    conversationId: ChatConversation.directConversationId(adminId, matched.id),
                                    recipientId: matched.id,
                                    recipientName: matched.name,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext ctx, Worker w, WorkerProvider prov) async {
    final ok = await showDialog<bool>(context: ctx, builder: (c) => AlertDialog(
      title: const Text('Remove Worker'),
      content: Text('Remove "${w.name}"?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('Remove')),
      ],
    ));
    if (ok == true && mounted) await prov.deleteWorker(w.id);
  }

  Future<void> _showAddWorkerSheet(BuildContext context) async {
    final prov = context.read<WorkerProvider>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    WorkerRole role = WorkerRole.picker;
    String? supervisorId;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 24, top: 24, left: 24, right: 24),
        decoration: BoxDecoration(color: Theme.of(ctx).colorScheme.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withAlpha(80), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Text('Add New Worker', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          TextField(controller: nameCtrl, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Full Name *', prefixIcon: const Icon(Icons.badge_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true)),
          const SizedBox(height: 12),
          TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'Email *', prefixIcon: const Icon(Icons.email_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true)),
          const SizedBox(height: 12),
          TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone', prefixIcon: const Icon(Icons.phone_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true)),
          const SizedBox(height: 12),
          DropdownButtonFormField<WorkerRole>(
            value: role,
            decoration: InputDecoration(labelText: 'Role', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
            items: WorkerRole.values.map((r) => DropdownMenuItem(value: r, child: Text(enumLabel(r.name)))).toList(),
            onChanged: (v) => setModal(() => role = v!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: supervisorId,
            decoration: InputDecoration(labelText: 'Supervisor (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
            items: [
              const DropdownMenuItem(value: null, child: Text('None')),
              ...prov.getSupervisors().map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))),
            ],
            onChanged: (v) => setModal(() => supervisorId = v),
          ),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty) return;
              final worker = prov.createWorker(name: nameCtrl.text.trim(), email: emailCtrl.text.trim(), phone: phoneCtrl.text.trim(), role: role, supervisorId: supervisorId);
              await prov.addWorker(worker);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('Add Worker', style: TextStyle(fontSize: 16)),
          )),
        ])),
      )),
    );
    nameCtrl.dispose(); emailCtrl.dispose(); phoneCtrl.dispose();
  }
}

class _WorkerCard extends StatelessWidget {
  final Worker worker;
  final List<Worker> allWorkers;
  final bool isAdmin;
  final VoidCallback? onDelete;
  final VoidCallback onMessage;
  const _WorkerCard({required this.worker, required this.allWorkers, required this.isAdmin, this.onDelete, required this.onMessage});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _statusColor(worker.status);
    final supervisor = allWorkers.where((w) => w.id == worker.supervisorId).firstOrNull;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 22, backgroundColor: theme.colorScheme.primaryContainer, child: Text(initials(worker.name), style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimaryContainer))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(worker.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis),
              Text(worker.email, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(140)), overflow: TextOverflow.ellipsis),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: statusColor.withAlpha(30), borderRadius: BorderRadius.circular(12), border: Border.all(color: statusColor.withAlpha(100))),
              child: Text(worker.status.name.toUpperCase(), style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            _chip(theme, Icons.work_outline_rounded, enumLabel(worker.role.name)),
            if (worker.phone.isNotEmpty) _chip(theme, Icons.phone_outlined, worker.phone),
            if (supervisor != null) _chip(theme, Icons.supervisor_account_rounded, supervisor.name),
            _chip(theme, Icons.task_alt_rounded, '${worker.tasksCompleted} tasks done'),
            _chip(theme, Icons.star_rounded, '${worker.performanceRating.toStringAsFixed(1)} ⭐'),
          ]),
          if (worker.skills.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: worker.skills.map((s) => Chip(label: Text(s, style: const TextStyle(fontSize: 11)), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, padding: EdgeInsets.zero, visualDensity: VisualDensity.compact)).toList()),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: onMessage,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: const Text('Message'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
            )),
            if (onDelete != null) ...[
              const SizedBox(width: 8),
              IconButton(onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded), color: theme.colorScheme.error, tooltip: 'Remove'),
            ],
          ]),
        ]),
      ),
    );
  }

  Widget _chip(ThemeData theme, IconData icon, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 13, color: theme.colorScheme.onSurface.withAlpha(140)),
    const SizedBox(width: 3),
    Text(label, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(160))),
  ]);

  Color _statusColor(WorkerStatus s) {
    switch (s) {
      case WorkerStatus.available: return Colors.green;
      case WorkerStatus.busy: return Colors.orange;
      case WorkerStatus.onBreak: return Colors.blue;
      case WorkerStatus.offDuty: return Colors.grey;
    }
  }
}

class _FChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? color;
  final VoidCallback onTap;
  const _FChip({required this.label, required this.selected, this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(color: selected ? c : c.withAlpha(20), borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? c : c.withAlpha(60))),
        child: Text(label, style: TextStyle(color: selected ? Colors.white : c, fontWeight: FontWeight.w600, fontSize: 13)),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _MiniStat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withAlpha(60))),
    child: Text('$value $label', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
  );
}