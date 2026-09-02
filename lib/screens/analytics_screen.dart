import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/models/worker.dart';

/// Admin analytics screen with charts for task, inventory, and employee metrics.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProv = context.watch<TaskProvider>();
    final inventoryProv = context.watch<InventoryProvider>();
    final workerProv = context.watch<WorkerProvider>();

    final tasks = taskProv.allTasks;
    final products = inventoryProv.allProducts;
    final workers = workerProv.workers;

    final pending = tasks.where((t) => t.status == TaskStatus.pending).length;
    final inProgress = tasks.where((t) => t.status == TaskStatus.inProgress).length;
    final completed = tasks.where((t) => t.status == TaskStatus.completed).length;
    final cancelled = tasks.where((t) => t.status == TaskStatus.cancelled).length;

    final normal = products.where((p) => p.quantity > p.minStockLevel * 2).length;
    final low = products.where((p) => p.quantity <= p.minStockLevel * 2 && p.quantity > p.minStockLevel).length;
    final critical = products.where((p) => p.quantity <= p.minStockLevel).length;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('Analytics')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary stats
            const _SectionTitle('Overview'),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.0,
              children: [
                _MiniStat(label: 'Total Tasks', value: '${tasks.length}', color: theme.colorScheme.primary),
                _MiniStat(label: 'Completed', value: '$completed', color: Colors.green),
                _MiniStat(label: 'Overdue', value: '${tasks.where((t) => t.isOverdue).length}', color: theme.colorScheme.error),
              ],
            ),
            const SizedBox(height: 28),

            // Task Status Pie chart
            const _SectionTitle('Task Status Distribution'),
            const SizedBox(height: 16),
            _ChartCard(
              height: 240,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sections: [
                          if (pending > 0) PieChartSectionData(color: Colors.orange, value: pending.toDouble(), title: '$pending', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), radius: 60),
                          if (inProgress > 0) PieChartSectionData(color: Colors.blue, value: inProgress.toDouble(), title: '$inProgress', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), radius: 60),
                          if (completed > 0) PieChartSectionData(color: Colors.green, value: completed.toDouble(), title: '$completed', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), radius: 60),
                          if (cancelled > 0) PieChartSectionData(color: Colors.grey, value: cancelled.toDouble(), title: '$cancelled', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), radius: 60),
                        ],
                        centerSpaceRadius: 36,
                        sectionsSpace: 3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Legend(color: Colors.orange, label: 'Pending', value: pending),
                      _Legend(color: Colors.blue, label: 'In Progress', value: inProgress),
                      _Legend(color: Colors.green, label: 'Completed', value: completed),
                      _Legend(color: Colors.grey, label: 'Cancelled', value: cancelled),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // Inventory bar chart
            const _SectionTitle('Inventory Health'),
            const SizedBox(height: 16),
            _ChartCard(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (products.length + 2).toDouble(),
                  barGroups: [
                    _bar(0, normal.toDouble(), Colors.green),
                    _bar(1, low.toDouble(), Colors.orange),
                    _bar(2, critical.toDouble(), Colors.red),
                  ],
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, _) {
                          const labels = ['Normal', 'Low Stock', 'Critical'];
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(labels[v.toInt()], style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withAlpha(170))),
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

            const SizedBox(height: 28),

            // Employee performance bar chart
            const _SectionTitle('Employee Performance Ratings'),
            const SizedBox(height: 16),
            if (workers.isEmpty)
              const Text('No worker data available')
            else
              _ChartCard(
                height: 220,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: 5.5,
                    barGroups: workers.asMap().entries.map((e) {
                      return BarChartGroupData(
                        x: e.key,
                        barRods: [BarChartRodData(toY: e.value.performanceRating, color: theme.colorScheme.secondary, width: 24, borderRadius: const BorderRadius.vertical(top: Radius.circular(6)))],
                      );
                    }).toList(),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1, reservedSize: 28, getTitlesWidget: (v, _) => Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 10)))),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, _) {
                            final idx = v.toInt();
                            if (idx >= workers.length) return const SizedBox.shrink();
                            final name = workers[idx].name.split(' ').first;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(name, style: const TextStyle(fontSize: 10)),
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

            const SizedBox(height: 28),

            // Worker status donut
            const _SectionTitle('Worker Availability'),
            const SizedBox(height: 16),
            _ChartCard(
              height: 200,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sections: [
                          PieChartSectionData(color: Colors.green, value: workers.where((w) => w.status == WorkerStatus.available).length.toDouble(), title: '${workers.where((w) => w.status == WorkerStatus.available).length}', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), radius: 50),
                          PieChartSectionData(color: Colors.orange, value: workers.where((w) => w.status == WorkerStatus.busy).length.toDouble(), title: '${workers.where((w) => w.status == WorkerStatus.busy).length}', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), radius: 50),
                          PieChartSectionData(color: Colors.blue, value: workers.where((w) => w.status == WorkerStatus.onBreak).length.toDouble(), title: '${workers.where((w) => w.status == WorkerStatus.onBreak).length}', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), radius: 50),
                          PieChartSectionData(color: Colors.grey, value: workers.where((w) => w.status == WorkerStatus.offDuty).length.toDouble(), title: '${workers.where((w) => w.status == WorkerStatus.offDuty).length}', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), radius: 50),
                        ],
                        centerSpaceRadius: 30,
                        sectionsSpace: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Legend(color: Colors.green, label: 'Available', value: workers.where((w) => w.status == WorkerStatus.available).length),
                      _Legend(color: Colors.orange, label: 'Busy', value: workers.where((w) => w.status == WorkerStatus.busy).length),
                      _Legend(color: Colors.blue, label: 'On Break', value: workers.where((w) => w.status == WorkerStatus.onBreak).length),
                      _Legend(color: Colors.grey, label: 'Off Duty', value: workers.where((w) => w.status == WorkerStatus.offDuty).length),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _bar(int x, double y, Color color) => BarChartGroupData(
        x: x,
        barRods: [BarChartRodData(toY: y, color: color, width: 40, borderRadius: const BorderRadius.vertical(top: Radius.circular(6)))],
      );
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold));
}

class _ChartCard extends StatelessWidget {
  final Widget child;
  final double height;
  const _ChartCard({required this.child, required this.height});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: theme.colorScheme.shadow.withAlpha(20), blurRadius: 8, offset: const Offset(0, 2))],
        border: Border.all(color: theme.colorScheme.outline.withAlpha(30)),
      ),
      child: child,
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int value;
  const _Legend({required this.color, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$label ($value)', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withAlpha(180))),
        ]),
      );
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(60))),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(value, style: theme.textTheme.headlineMedium?.copyWith(color: color, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(170)), textAlign: TextAlign.center),
      ]),
    );
  }
}
