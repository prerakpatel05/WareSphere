import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/worker_presence.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/api_reports_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin employee monitoring screen — live per-worker presence, task view &
/// completion stats backed by Firestore worker profiles, presence, and TaskProvider.
class EmployeeMonitorScreen extends StatefulWidget {
  final Duration refreshInterval;
  final bool embedded;
  final VoidCallback? onMenuPressed;

  const EmployeeMonitorScreen({
    super.key,
    this.refreshInterval = const Duration(seconds: 10),
    this.embedded = false,
    this.onMenuPressed,
  });

  @override
  State<EmployeeMonitorScreen> createState() => _EmployeeMonitorScreenState();
}

class _EmployeeMonitorScreenState extends State<EmployeeMonitorScreen> {
  Timer? _expiryTicker;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _expiryTicker = Timer.periodic(widget.refreshInterval, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expiryTicker?.cancel();
    _expiryTicker = null;
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh(
    AdminWorkersProvider workersProv,
    PresenceProvider presenceProv,
  ) async {
    await Future.wait([
      workersProv.loadWorkers(),
      presenceProv.loadPresence(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workersProv = context.watch<AdminWorkersProvider>();
    final presenceProv = context.watch<PresenceProvider>();
    final allActive = workersProv.activeWorkers;
    final now = presenceProv.currentTime();

    final q = _query.trim().toLowerCase();
    final workers = q.isEmpty
        ? allActive
        : allActive.where((w) {
            return w.name.toLowerCase().contains(q) ||
                w.displayContact.toLowerCase().contains(q) ||
                (w.department?.toLowerCase().contains(q) ?? false);
          }).toList();

    final activeNowCount =
        allActive.where((w) => presenceProv.isWorkerActiveNow(w.id)).length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        leading: widget.embedded && widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open navigation menu',
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: const Text('Employees'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => _refresh(workersProv, presenceProv),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(workersProv, presenceProv),
        child: workersProv.isLoading && allActive.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  WmsSkeletonBox(height: 82, radius: 18),
                  SizedBox(height: 12),
                  WmsSkeletonBox(height: 112, radius: 18),
                  SizedBox(height: 12),
                  WmsSkeletonBox(height: 112, radius: 18),
                ],
              )
            : workersProv.error != null && allActive.isEmpty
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
                          Text(workersProv.error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _refresh(workersProv, presenceProv),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : allActive.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 96),
                          EmptyState(
                            icon: Icons.people_outline_rounded,
                            title: 'No Active Employees Found',
                            subtitle: 'Approved workers will appear here once active',
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        itemCount: workers.length + 1,
                        itemBuilder: (ctx, index) {
                          if (index == 0) {
                            return Column(
                              children: [
                                WmsHeroBanner(
                                  title: 'Live Floor Team',
                                  subtitle:
                                      'Real-time foreground presence and task throughput',
                                  metrics: [
                                    WmsHeroMetric(
                                      value: '$activeNowCount',
                                      label: 'Active Now',
                                      valueColor: const Color(0xFF4CC4A6),
                                    ),
                                    WmsHeroMetric(
                                      value: '${allActive.length - activeNowCount}',
                                      label: 'Away / Offline',
                                      valueColor: Colors.white,
                                    ),
                                    WmsHeroMetric(
                                      value: '${allActive.length}',
                                      label: 'Total Active',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                WmsSearchField(
                                  controller: _searchCtrl,
                                  hintText: 'Search employees by name or department',
                                  hasQuery: _query.isNotEmpty,
                                  onChanged: (v) => setState(() => _query = v),
                                  onClear: () => setState(() {
                                    _searchCtrl.clear();
                                    _query = '';
                                  }),
                                ),
                                const SizedBox(height: 16),
                                if (workers.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 24),
                                    child: EmptyState(
                                      icon: Icons.search_off_rounded,
                                      title: 'No matching employees',
                                      subtitle: 'Try a different search query.',
                                    ),
                                  ),
                              ],
                            );
                          }
                          final worker = workers[index - 1];
                          return _EmployeeCard(
                            worker: worker,
                            presence: presenceProv.presenceFor(worker.id),
                            now: now,
                          );
                        },
                      ),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final User worker;
  final WorkerPresence? presence;
  final DateTime now;

  const _EmployeeCard({
    required this.worker,
    required this.presence,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProv = context.watch<TaskProvider>();
    ApiReportsProvider? apiProv;
    try {
      apiProv = context.watch<ApiReportsProvider>();
    } on ProviderNotFoundException catch (_) {}
    final apiPerf = apiProv?.performanceForWorker(worker.id);
    final apiMetrics = apiPerf?['metrics'] as Map<String, dynamic>?;
    final workerTasks = taskProv.getTasksForWorker(worker.id);
    final completedCount =
        workerTasks.where((t) => t.status == TaskStatus.completed).length;
    final overdueCount = workerTasks.where((t) => t.isOverdue).length;
    final completionRate =
        workerTasks.isEmpty ? 0.0 : completedCount / workerTasks.length;

    final isOnline = presence?.isActiveNow(now) ?? false;
    final presenceText = presence?.statusLabel(now) ?? 'No activity yet';
    final subtitleLine = (worker.department?.isNotEmpty ?? false)
        ? '${worker.department} • ${worker.displayContact}'
        : worker.displayContact;

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.zero,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(WareSphereRadius.card),
          ),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          onExpansionChanged: (expanded) {
            if (expanded && apiProv != null) {
              apiProv.loadWorkerPerformance(worker.id);
            }
          },
          leading: Stack(
            children: [
              WmsAvatar(name: worker.name, radius: 24),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: isOnline
                        ? WareSphereColors.success
                        : WareSphereColors.secondaryText,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.cardTheme.color ?? theme.colorScheme.surface,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          title: Text(
            worker.name,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                subtitleLine,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isOnline
                          ? WareSphereColors.success
                          : WareSphereColors.secondaryText,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      presenceText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isOnline ? WareSphereColors.success : null,
                        fontWeight: isOnline ? FontWeight.w600 : FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: completionRate,
                        backgroundColor: theme.brightness == Brightness.dark
                            ? WareSphereColors.darkElevatedCard
                            : WareSphereColors.subtleFillLight,
                        color: WareSphereColors.success,
                        minHeight: 6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(completionRate * 100).toStringAsFixed(0)}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: WareSphereColors.success,
                    ),
                  ),
                ],
              ),
            ],
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$completedCount/${workerTasks.length} done',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${workerTasks.length} tasks',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          children: [
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                _MiniStat(
                  label: 'Total',
                  value: '${workerTasks.length}',
                  color: theme.colorScheme.onSurface,
                ),
                const SizedBox(width: 8),
                _MiniStat(
                  label: 'Done',
                  value: '$completedCount',
                  color: WareSphereColors.success,
                ),
                const SizedBox(width: 8),
                _MiniStat(
                  label: 'Overdue',
                  value: '$overdueCount',
                  color: WareSphereColors.error,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (apiMetrics != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: WareSphereColors.softMustard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: WareSphereColors.mustard.withAlpha(80),
                  ),
                ),
                child: Text(
                  'API Performance: ${apiMetrics['completionRate'] ?? 0}% done (${apiMetrics['completed'] ?? 0}/${apiMetrics['total'] ?? 0})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WareSphereColors.charcoal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (workerTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('No tasks assigned', style: theme.textTheme.bodySmall),
              )
            else ...[
              ...workerTasks.take(3).map(
                    (t) => TaskCard(
                      task: t,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TaskDetailScreen(taskId: t.id),
                        ),
                      ),
                    ),
                  ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TasksScreen(
                        filterWorkerId: worker.id,
                        filterWorkerName: worker.name,
                      ),
                    ),
                  ),
                  child: Text('View all ${workerTasks.length} tasks →'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark
              ? WareSphereColors.darkElevatedCard
              : WareSphereColors.subtleFillLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
