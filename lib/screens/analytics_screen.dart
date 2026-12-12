import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/api_reports_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

enum _AnalyticsRange {
  today('Today'),
  week('7 Days'),
  month('30 Days'),
  all('All Time');

  final String label;
  const _AnalyticsRange(this.label);
}

/// Admin analytics screen backed strictly by live Firestore streams and
/// verified REST API reports — zero mock analytics or fabricated history.
class AnalyticsScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onMenuPressed;

  const AnalyticsScreen({
    super.key,
    this.embedded = false,
    this.onMenuPressed,
  });

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _AnalyticsRange _range = _AnalyticsRange.all;
  int _touchedTaskSlice = -1;

  ApiReportsProvider? _tryWatchApi(BuildContext context) {
    try {
      return context.watch<ApiReportsProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  ApiReportsProvider? _tryReadApi(BuildContext context) {
    try {
      return context.read<ApiReportsProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  AdminWorkersProvider? _tryWatchAdminWorkers(BuildContext context) {
    try {
      return context.watch<AdminWorkersProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  PresenceProvider? _tryWatchPresence(BuildContext context) {
    try {
      return context.watch<PresenceProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tryReadApi(context)?.loadOverview();
    });
  }

  DateTime? _rangeCutoff(DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    switch (_range) {
      case _AnalyticsRange.today:
        return todayStart;
      case _AnalyticsRange.week:
        return todayStart.subtract(const Duration(days: 6));
      case _AnalyticsRange.month:
        return todayStart.subtract(const Duration(days: 29));
      case _AnalyticsRange.all:
        return null;
    }
  }

  List<Task> _filterTasksByRange(List<Task> tasks, DateTime now) {
    final cutoff = _rangeCutoff(now);
    if (cutoff == null) return tasks;
    return tasks.where((t) {
      final ref = (t.completedDate ?? t.createdAt).toLocal();
      return !ref.isBefore(cutoff);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProv = context.watch<TaskProvider>();
    final inventoryProv = context.watch<InventoryProvider>();
    final adminWorkersProv = _tryWatchAdminWorkers(context);
    final presenceProv = _tryWatchPresence(context);
    final apiProv = _tryWatchApi(context);

    final now = DateTime.now();
    final tasks = _filterTasksByRange(taskProv.allTasks, now);
    final products = inventoryProv.allProducts;

    final pending = tasks.where((t) => t.status == TaskStatus.pending).length;
    final inProgress =
        tasks.where((t) => t.status == TaskStatus.inProgress).length;
    final completed =
        tasks.where((t) => t.status == TaskStatus.completed).length;
    final cancelled =
        tasks.where((t) => t.status == TaskStatus.cancelled).length;
    final overdue = tasks.where((t) => t.isOverdue).length;
    final completionPct =
        tasks.isEmpty ? 0 : ((completed / tasks.length) * 100).round();

    final normal =
        products.where((p) => p.quantity > p.minStockLevel * 2).length;
    final low = products
        .where((p) =>
            p.quantity <= p.minStockLevel * 2 && p.quantity > p.minStockLevel)
        .length;
    final critical =
        products.where((p) => p.quantity <= p.minStockLevel).length;

    final activeWorkers = adminWorkersProv?.activeWorkers ?? const <User>[];
    final pendingWorkersCount =
        adminWorkersProv?.pendingWorkers.length ?? 0;
    final inactiveWorkersCount =
        adminWorkersProv?.inactiveWorkers.length ?? 0;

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
        title: const Text('Analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh analytics',
            onPressed: () {
              taskProv.loadTasks();
              inventoryProv.loadProducts();
              adminWorkersProv?.loadWorkers();
              presenceProv?.loadPresence();
              apiProv?.loadOverview();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([
          taskProv.loadTasks(),
          inventoryProv.loadProducts(),
          if (adminWorkersProv != null) adminWorkersProv.loadWorkers(),
          if (presenceProv != null) presenceProv.loadPresence(),
          if (apiProv != null) apiProv.loadOverview(),
        ]),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Time Filters
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _AnalyticsRange.values.map((r) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(r.label),
                        selected: _range == r,
                        onSelected: (_) => setState(() => _range = r),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // Summary metrics (2x2 clean grid)
              WmsSectionHeader(
                title: 'Performance Snapshot',
                subtitle: '${_range.label} live warehouse metrics',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Total Tasks',
                      value: '${tasks.length}',
                      icon: Icons.assignment_outlined,
                      accent: theme.brightness == Brightness.dark
                          ? WareSphereColors.mustard
                          : WareSphereColors.charcoal,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      label: 'Completion',
                      value: '$completionPct%',
                      subtitle: '$completed done',
                      icon: Icons.check_circle_outline_rounded,
                      accent: WareSphereColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'In Progress',
                      value: '$inProgress',
                      subtitle: '$pending pending',
                      icon: Icons.timelapse_rounded,
                      accent: WareSphereColors.mustardHover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      label: 'Overdue',
                      value: '$overdue',
                      subtitle: '$critical critical SKUs',
                      icon: Icons.warning_amber_rounded,
                      accent: WareSphereColors.error,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Task Status Doughnut with Centre Value
              const WmsSectionHeader(
                title: 'Task Status Distribution',
                subtitle: 'Tap any slice to inspect count',
              ),
              const SizedBox(height: 12),
              WmsSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: (taskProv.isLoading && taskProv.allTasks.isEmpty)
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 12),
                              Text('Loading task metrics...'),
                            ],
                          ),
                        ),
                      )
                    : (taskProv.error != null && taskProv.allTasks.isEmpty)
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 40,
                                    color: theme.colorScheme.error,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    taskProv.error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: theme.colorScheme.error),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: taskProv.loadTasks,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : (pending + inProgress + completed + cancelled == 0)
                            ? const EmptyState(
                                icon: Icons.pie_chart_outline_rounded,
                                title: 'No tasks yet',
                                subtitle:
                                    'Tasks matching the selected period will chart here.',
                              )
                            : SizedBox(
                                height: 220,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          PieChart(
                                            PieChartData(
                                              pieTouchData: PieTouchData(
                                                touchCallback: (event, resp) {
                                                  setState(() {
                                                    if (!event
                                                            .isInterestedForInteractions ||
                                                        resp == null ||
                                                        resp.touchedSection ==
                                                            null) {
                                                      _touchedTaskSlice = -1;
                                                    } else {
                                                      _touchedTaskSlice = resp
                                                          .touchedSection!
                                                          .touchedSectionIndex;
                                                    }
                                                  });
                                                },
                                              ),
                                              sections: _buildTaskSlices(
                                                pending: pending,
                                                inProgress: inProgress,
                                                completed: completed,
                                                cancelled: cancelled,
                                              ),
                                              centerSpaceRadius: 42,
                                              sectionsSpace: 3,
                                            ),
                                          ),
                                          Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '$completionPct%',
                                                style: theme.textTheme.titleLarge
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              Text(
                                                'Complete',
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _Legend(
                                          color: WareSphereColors.mustard,
                                          label: 'Pending',
                                          value: pending,
                                        ),
                                        _Legend(
                                          color: WareSphereColors.info,
                                          label: 'In Progress',
                                          value: inProgress,
                                        ),
                                        _Legend(
                                          color: WareSphereColors.success,
                                          label: 'Completed',
                                          value: completed,
                                        ),
                                        _Legend(
                                          color: WareSphereColors.secondaryText,
                                          label: 'Cancelled',
                                          value: cancelled,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
              ),

              const SizedBox(height: 24),

              // Daily Task Completion Trend Line Chart (real timestamps only)
              const WmsSectionHeader(
                title: 'Daily Completion Trend',
                subtitle: 'Actual completed tasks by completion date',
              ),
              const SizedBox(height: 12),
              _DailyCompletionTrendCard(tasks: tasks),

              const SizedBox(height: 24),

              // Employee Productivity Horizontal Bars (real Firestore data)
              const WmsSectionHeader(
                title: 'Employee Productivity',
                subtitle: 'Completion ratio across active warehouse workers',
              ),
              const SizedBox(height: 12),
              _EmployeeProductivityCard(
                workers: activeWorkers,
                tasks: tasks,
                isLoading: adminWorkersProv?.isLoading ?? false,
              ),

              const SizedBox(height: 24),

              // Inventory Health Bar Chart
              const WmsSectionHeader(
                title: 'Inventory Health',
                subtitle: 'Stock distribution vs minimum thresholds',
              ),
              const SizedBox(height: 12),
              WmsSurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                child: inventoryProv.isLoading && products.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : products.isEmpty
                        ? const EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'No inventory records',
                            subtitle:
                                'Add products to monitor healthy, low, and critical stock levels.',
                          )
                        : SizedBox(
                            height: 210,
                            child: BarChart(
                              BarChartData(
                                alignment: BarChartAlignment.spaceAround,
                                maxY: (products.length + 2).toDouble(),
                                barTouchData: BarTouchData(
                                  enabled: true,
                                  touchTooltipData: BarTouchTooltipData(
                                    tooltipBgColor: WareSphereColors.charcoal,
                                    getTooltipItem:
                                        (group, _, rod, __) {
                                      const names = [
                                        'Healthy',
                                        'Low Stock',
                                        'Critical'
                                      ];
                                      final label = group.x < names.length
                                          ? names[group.x]
                                          : '';
                                      return BarTooltipItem(
                                        '$label\n${rod.toY.toInt()} SKUs',
                                        const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                barGroups: [
                                  _bar(0, normal.toDouble(),
                                      WareSphereColors.success),
                                  _bar(1, low.toDouble(),
                                      WareSphereColors.mustard),
                                  _bar(2, critical.toDouble(),
                                      WareSphereColors.error),
                                ],
                                titlesData: FlTitlesData(
                                  leftTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (v, _) {
                                        const labels = [
                                          'Healthy',
                                          'Low Stock',
                                          'Critical'
                                        ];
                                        final idx = v.toInt();
                                        if (idx < 0 || idx >= labels.length) {
                                          return const SizedBox.shrink();
                                        }
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(top: 8),
                                          child: Text(
                                            labels[idx],
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                gridData: const FlGridData(show: false),
                              ),
                            ),
                          ),
              ),

              const SizedBox(height: 24),

              // Worker Presence Statistics (live PresenceProvider + AdminWorkersProvider)
              const WmsSectionHeader(
                title: 'Worker Presence Statistics',
                subtitle: 'Live foreground presence & onboarding status',
              ),
              const SizedBox(height: 12),
              _WorkerPresenceCard(
                activeWorkers: activeWorkers,
                pendingCount: pendingWorkersCount,
                inactiveCount: inactiveWorkersCount,
                presenceProv: presenceProv,
              ),

              if (apiProv != null) ...[
                const SizedBox(height: 24),
                _ApiReportsSection(apiProv: apiProv),
              ],
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  List<PieChartSectionData> _buildTaskSlices({
    required int pending,
    required int inProgress,
    required int completed,
    required int cancelled,
  }) {
    final entries = <(String, int, Color)>[
      if (pending > 0) ('Pending', pending, WareSphereColors.mustard),
      if (inProgress > 0) ('In Progress', inProgress, WareSphereColors.info),
      if (completed > 0) ('Completed', completed, WareSphereColors.success),
      if (cancelled > 0) ('Cancelled', cancelled, WareSphereColors.secondaryText),
    ];

    return [
      for (var i = 0; i < entries.length; i++)
        PieChartSectionData(
          color: entries[i].$3,
          value: entries[i].$2.toDouble(),
          title: '${entries[i].$2}',
          titleStyle: TextStyle(
            color: entries[i].$3 == WareSphereColors.mustard
                ? WareSphereColors.charcoal
                : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: _touchedTaskSlice == i ? 14 : 12,
          ),
          radius: _touchedTaskSlice == i ? 48 : 40,
        ),
    ];
  }

  BarChartGroupData _bar(int x, double y, Color color) => BarChartGroupData(
        x: x,
        barRods: [
          BarChartRodData(
            toY: y,
            color: color,
            width: 36,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          ),
        ],
      );
}

class _DailyCompletionTrendCard extends StatelessWidget {
  final List<Task> tasks;
  const _DailyCompletionTrendCard({required this.tasks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completedTasks = tasks
        .where(
            (t) => t.status == TaskStatus.completed && t.completedDate != null)
        .toList();

    if (completedTasks.isEmpty) {
      return const WmsSurfaceCard(
        child: EmptyState(
          icon: Icons.show_chart_rounded,
          title: 'No completed tasks in period',
          subtitle:
              'Daily trend points appear automatically as tasks are completed.',
        ),
      );
    }

    final countsByDay = <DateTime, int>{};
    for (final task in completedTasks) {
      final d = task.completedDate!.toLocal();
      final day = DateTime(d.year, d.month, d.day);
      countsByDay[day] = (countsByDay[day] ?? 0) + 1;
    }

    final sortedDays = countsByDay.keys.toList()..sort();
    final spots = <FlSpot>[
      for (var i = 0; i < sortedDays.length; i++)
        FlSpot(i.toDouble(), countsByDay[sortedDays[i]]!.toDouble()),
    ];
    final maxCount = countsByDay.values.reduce((a, b) => a > b ? a : b);

    return WmsSurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 18, 18, 12),
      child: SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: (maxCount + 1).toDouble(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 1,
              getDrawingHorizontalLine: (_) => FlLine(
                color: theme.colorScheme.outline.withAlpha(60),
                strokeWidth: 1,
              ),
            ),
            borderData: FlBorderData(show: false),
            lineTouchData: LineTouchData(
              enabled: true,
              touchTooltipData: LineTouchTooltipData(
                tooltipBgColor: WareSphereColors.charcoal,
                getTooltipItems: (touched) => touched.map((spot) {
                  final idx = spot.x.toInt();
                  final dayLabel = idx >= 0 && idx < sortedDays.length
                      ? DateFormat('dd MMM').format(sortedDays[idx])
                      : '';
                  return LineTooltipItem(
                    '$dayLabel: ${spot.y.toInt()} done',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  );
                }).toList(),
              ),
            ),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 28,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: sortedDays.length > 5
                      ? (sortedDays.length / 4).ceilToDouble()
                      : 1,
                  getTitlesWidget: (v, _) {
                    final idx = v.toInt();
                    if (idx < 0 || idx >= sortedDays.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('dd/MM').format(sortedDays[idx]),
                        style: theme.textTheme.labelSmall,
                      ),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: sortedDays.length > 2,
                color: WareSphereColors.mustard,
                barWidth: 3,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                    radius: 4,
                    color: WareSphereColors.charcoal,
                    strokeWidth: 2,
                    strokeColor: WareSphereColors.mustard,
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  color: WareSphereColors.mustard.withAlpha(42),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmployeeProductivityCard extends StatelessWidget {
  final List<User> workers;
  final List<Task> tasks;
  final bool isLoading;

  const _EmployeeProductivityCard({
    required this.workers,
    required this.tasks,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isLoading && workers.isEmpty) {
      return const WmsSurfaceCard(
        child: WmsSkeletonBox(height: 110, radius: 12),
      );
    }
    if (workers.isEmpty) {
      return const WmsSurfaceCard(
        child: EmptyState(
          icon: Icons.people_outline_rounded,
          title: 'No active workers',
          subtitle: 'Worker productivity appears here once accounts are active.',
        ),
      );
    }

    final rows = workers.map((w) {
      final assigned = tasks
          .where((t) =>
              t.assignedWorkerId == w.id ||
              t.assignedWorkerIds.contains(w.id))
          .toList();
      final done =
          assigned.where((t) => t.status == TaskStatus.completed).length;
      final ratio = assigned.isEmpty ? 0.0 : done / assigned.length;
      return (worker: w, done: done, total: assigned.length, ratio: ratio);
    }).toList()
      ..sort((a, b) => b.ratio.compareTo(a.ratio));

    return WmsSurfaceCard(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    WmsAvatar(name: rows[i].worker.name, radius: 15),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        rows[i].worker.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${rows[i].done}/${rows[i].total} (${(rows[i].ratio * 100).round()}%)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: rows[i].ratio >= 0.7
                            ? WareSphereColors.success
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: rows[i].ratio,
                    backgroundColor: theme.brightness == Brightness.dark
                        ? WareSphereColors.darkElevatedCard
                        : WareSphereColors.subtleFillLight,
                    color: rows[i].ratio >= 0.7
                        ? WareSphereColors.success
                        : WareSphereColors.mustard,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _WorkerPresenceCard extends StatelessWidget {
  final List<User> activeWorkers;
  final int pendingCount;
  final int inactiveCount;
  final PresenceProvider? presenceProv;

  const _WorkerPresenceCard({
    required this.activeWorkers,
    required this.pendingCount,
    required this.inactiveCount,
    required this.presenceProv,
  });

  @override
  Widget build(BuildContext context) {
    final activeNow = activeWorkers
        .where((w) => presenceProv?.isWorkerActiveNow(w.id) ?? false)
        .length;
    final away = activeWorkers.length - activeNow;

    if (activeWorkers.isEmpty && pendingCount == 0 && inactiveCount == 0) {
      return const WmsSurfaceCard(
        child: EmptyState(
          icon: Icons.sensors_off_rounded,
          title: 'No worker profiles yet',
          subtitle: 'Live presence counts will populate as workers sign in.',
        ),
      );
    }

    return WmsSurfaceCard(
      child: Row(
        children: [
          Expanded(
            child: _PresencePillStat(
              label: 'Active Now',
              value: '$activeNow',
              color: WareSphereColors.success,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _PresencePillStat(
              label: 'Away',
              value: '$away',
              color: WareSphereColors.info,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _PresencePillStat(
              label: 'Pending',
              value: '$pendingCount',
              color: WareSphereColors.mustardHover,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _PresencePillStat(
              label: 'Inactive',
              value: '$inactiveCount',
              color: WareSphereColors.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _PresencePillStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _PresencePillStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color accent;

  const _MetricCard({
    required this.label,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WmsSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withAlpha(22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const Spacer(),
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _ApiReportsSection extends StatelessWidget {
  final ApiReportsProvider apiProv;
  const _ApiReportsSection({required this.apiProv});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = apiProv.taskReport;
    final reportSummary = report?['summary'] as Map<String, dynamic>?;
    final reportItems = (report?['items'] as List<dynamic>?) ?? const [];
    final lowStock = apiProv.lowStockReport;
    final lowStockItems = (lowStock?['items'] as List<dynamic>?) ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WmsSectionHeader(
          title: 'Backend REST API Reports',
          subtitle: 'Verified server-side metrics & RBAC audit',
          trailing: IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'Refresh API Reports',
            onPressed: apiProv.isLoading ? null : apiProv.loadOverview,
          ),
        ),
        const SizedBox(height: 10),
        if (apiProv.error != null)
          WmsSurfaceCard(
            color: WareSphereColors.error.withAlpha(18),
            borderColor: WareSphereColors.error.withAlpha(70),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: WareSphereColors.error,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    apiProv.error!,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final opt in <(String, String?)>[
                ('All', null),
                ('Pending', 'pending'),
                ('In Progress', 'inProgress'),
                ('Completed', 'completed'),
              ])
                ChoiceChip(
                  label: Text(opt.$1),
                  selected: apiProv.selectedTaskStatus == opt.$2,
                  onSelected: apiProv.isLoading
                      ? null
                      : (_) => apiProv.loadTaskReport(status: opt.$2),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (apiProv.isLoading && report == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (reportSummary != null)
            WmsSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tasks Report (${reportSummary['total'] ?? 0} matching • ${reportSummary['completionRate'] ?? 0}% done • ${reportSummary['overdue'] ?? 0} overdue)',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (reportItems.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...reportItems.take(5).map((raw) {
                      final item = raw as Map<String, dynamic>;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item['title'] ?? 'Task'}',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            WmsStatusPill.mustard(
                              label: '${item['status'] ?? ''}',
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          if (lowStockItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            WmsSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'API Low-Stock Report (${lowStock?['totalLowStock'] ?? lowStockItems.length})',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...lowStockItems.take(4).map((raw) {
                    final p = raw as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${p['name'] ?? p['sku']}: ${p['quantity']} left (min ${p['minStockLevel']})',
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int value;
  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              '$label ($value)',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ],
        ),
      );
}
