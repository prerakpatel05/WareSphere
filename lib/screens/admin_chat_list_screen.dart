import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/services/chat_service.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/utils/helpers.dart';

/// Admin's conversation list — one entry per worker with unread badge.
class AdminChatListScreen extends StatefulWidget {
  const AdminChatListScreen({super.key});

  @override
  State<AdminChatListScreen> createState() => _AdminChatListScreenState();
}

class _AdminChatListScreenState extends State<AdminChatListScreen> {
  Map<String, int> _unreadCounts = {};
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkerProvider>().loadWorkers();
      _refreshUnread();
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshUnread());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    final adminId = context.read<AuthProvider>().currentUser?.id ?? '';
    final workers = context.read<WorkerProvider>().workers;
    final counts = <String, int>{};
    for (final w in workers) {
      final convId = 'global_${w.id}';
      counts[w.id] = await ChatService.instance.getUnreadCount(convId, adminId);
    }
    if (mounted) setState(() => _unreadCounts = counts);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workerProv = context.watch<WorkerProvider>();
    final workers = workerProv.workers;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshUnread,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: SafeArea(
        child: workerProv.isLoading
            ? const Center(child: CircularProgressIndicator())
            : workers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline_rounded, size: 56, color: theme.colorScheme.onSurface.withAlpha(60)),
                        const SizedBox(height: 12),
                        Text('No workers found', style: theme.textTheme.titleMedium),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: workers.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                    itemBuilder: (ctx, i) {
                      final worker = workers[i];
                      final unread = _unreadCounts[worker.id] ?? 0;
                      return _WorkerChatTile(
                        worker: worker,
                        unreadCount: unread,
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                conversationId: 'global_${worker.id}',
                                recipientName: worker.name,
                              ),
                            ),
                          );
                          _refreshUnread();
                        },
                      );
                    },
                  ),
      ),
    );
  }
}

class _WorkerChatTile extends StatelessWidget {
  final Worker worker;
  final int unreadCount;
  final VoidCallback onTap;

  const _WorkerChatTile({
    required this.worker,
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _statusColor(worker.status);

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              initials(worker.name),
              style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimaryContainer),
            ),
          ),
          Positioned(
            right: 0, bottom: 0,
            child: Container(
              width: 12, height: 12,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
                border: Border.all(color: theme.colorScheme.surface, width: 2),
              ),
            ),
          ),
        ],
      ),
      title: Text(worker.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${_roleLabel(worker.role)} • ${worker.status.name}',
        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150)),
      ),
      trailing: unreadCount > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('$unreadCount', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
            )
          : Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurface.withAlpha(80)),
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

  String _roleLabel(WorkerRole r) {
    switch (r) {
      case WorkerRole.picker: return 'Picker';
      case WorkerRole.packer: return 'Packer';
      case WorkerRole.loader: return 'Loader';
      case WorkerRole.forkliftOperator: return 'Forklift Op.';
      case WorkerRole.supervisor: return 'Supervisor';
      case WorkerRole.auditor: return 'Auditor';
    }
  }
}
