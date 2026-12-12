import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin screen for onboarding & lifecycle management of Firebase worker accounts.
class AdminWorkersScreen extends StatefulWidget {
  final AccountStatus initialFilter;

  const AdminWorkersScreen({
    super.key,
    this.initialFilter = AccountStatus.pending,
  });

  @override
  State<AdminWorkersScreen> createState() => _AdminWorkersScreenState();
}

class _AdminWorkersScreenState extends State<AdminWorkersScreen> {
  late AccountStatus _filter = widget.initialFilter;
  final Set<String> _busyUserIds = {};

  Future<void> _runAction(
    String uid,
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (_busyUserIds.contains(uid)) return;
    setState(() => _busyUserIds.add(uid));
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Action failed: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prov = context.watch<AdminWorkersProvider>();
    final workers = prov.workersForStatus(_filter);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Workers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: prov.loadWorkers,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  _FilterTabChip(
                    label: 'Pending',
                    count: prov.pendingWorkers.length,
                    color: WareSphereColors.mustardHover,
                    selected: _filter == AccountStatus.pending,
                    onSelected: () =>
                        setState(() => _filter = AccountStatus.pending),
                  ),
                  const SizedBox(width: 8),
                  _FilterTabChip(
                    label: 'Active',
                    count: prov.activeWorkers.length,
                    color: WareSphereColors.success,
                    selected: _filter == AccountStatus.active,
                    onSelected: () =>
                        setState(() => _filter = AccountStatus.active),
                  ),
                  const SizedBox(width: 8),
                  _FilterTabChip(
                    label: 'Inactive',
                    count: prov.inactiveWorkers.length,
                    color: WareSphereColors.secondaryText,
                    selected: _filter == AccountStatus.inactive,
                    onSelected: () =>
                        setState(() => _filter = AccountStatus.inactive),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: prov.loadWorkers,
                child: prov.isLoading && prov.allWorkers.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [
                          WmsSkeletonBox(height: 112, radius: 18),
                          SizedBox(height: 12),
                          WmsSkeletonBox(height: 112, radius: 18),
                        ],
                      )
                    : prov.error != null && prov.allWorkers.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 48,
                                    color: theme.colorScheme.error,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    prov.error!,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: prov.loadWorkers,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : workers.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 80),
                                  EmptyState(
                                    icon: Icons.people_outline_rounded,
                                    title: 'No ${_filter.name} workers',
                                    subtitle:
                                        'Worker accounts in this status will appear here.',
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  24,
                                ),
                                itemCount: workers.length,
                                itemBuilder: (ctx, i) {
                                  final w = workers[i];
                                  final busy = _busyUserIds.contains(w.id);
                                  return _WorkerAccountCard(
                                    worker: w,
                                    busy: busy,
                                    onApprove:
                                        w.status == AccountStatus.pending
                                            ? () => _runAction(
                                                  w.id,
                                                  () => prov.approveWorker(w.id),
                                                  'Approved ${w.name}.',
                                                )
                                            : null,
                                    onDeactivate:
                                        w.status == AccountStatus.active
                                            ? () => _runAction(
                                                  w.id,
                                                  () => prov
                                                      .deactivateWorker(w.id),
                                                  'Deactivated ${w.name}.',
                                                )
                                            : null,
                                    onReactivate:
                                        w.status == AccountStatus.inactive
                                            ? () => _runAction(
                                                  w.id,
                                                  () => prov
                                                      .reactivateWorker(w.id),
                                                  'Reactivated ${w.name}.',
                                                )
                                            : null,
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
}

class _FilterTabChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterTabChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: color.withAlpha(32),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerAccountCard extends StatelessWidget {
  final User worker;
  final bool busy;
  final VoidCallback? onApprove;
  final VoidCallback? onDeactivate;
  final VoidCallback? onReactivate;

  const _WorkerAccountCard({
    required this.worker,
    required this.busy,
    this.onApprove,
    this.onDeactivate,
    this.onReactivate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = switch (worker.status) {
      AccountStatus.pending => WareSphereColors.mustardHover,
      AccountStatus.active => WareSphereColors.success,
      AccountStatus.inactive => WareSphereColors.secondaryText,
    };

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WmsAvatar(name: worker.name, radius: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      worker.displayContact,
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              WmsStatusPill(
                label: worker.status.name.toUpperCase(),
                backgroundColor: statusColor.withAlpha(24),
                foregroundColor: statusColor,
              ),
            ],
          ),
          if ((worker.department?.isNotEmpty ?? false) ||
              (worker.phone?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (worker.department?.isNotEmpty ?? false)
                  WmsStatusPill.neutral(
                    context: context,
                    label: 'Dept: ${worker.department}',
                  ),
                if (worker.phone?.isNotEmpty ?? false)
                  WmsStatusPill.neutral(
                    context: context,
                    label: 'Phone: ${worker.phone}',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onApprove != null)
                FilledButton.icon(
                  onPressed: busy ? null : onApprove,
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: WareSphereColors.charcoal,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text('Approve'),
                ),
              if (onDeactivate != null)
                OutlinedButton.icon(
                  onPressed: busy ? null : onDeactivate,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(Icons.block_rounded, size: 18),
                  label: const Text('Deactivate'),
                ),
              if (onReactivate != null)
                FilledButton.tonalIcon(
                  onPressed: busy ? null : onReactivate,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Reactivate'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
