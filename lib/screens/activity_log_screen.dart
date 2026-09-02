import 'package:flutter/material.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Admin activity log screen â€” audit trail of all actions.
class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});
  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  List<ActivityLog> _logs = [];
  bool _isLoading = true;
  ActivityEntityType? _filterType;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    _logs = await DataService.instance.getActivityLogs();
    setState(() => _isLoading = false);
  }

  List<ActivityLog> get _filteredLogs => _filterType == null
      ? _logs
      : _logs.where((l) => l.entityType == _filterType).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Activity Log'),
        actions: [
          PopupMenuButton<ActivityEntityType?>(
            icon: const Icon(Icons.filter_list_rounded),
            initialValue: _filterType,
            onSelected: (v) => setState(() => _filterType = v),
            itemBuilder: (_) => [
              const PopupMenuItem(value: null, child: Text('All')),
              ...ActivityEntityType.values.map(
                (t) => PopupMenuItem(value: t, child: Text(enumLabel(t.name))),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadLogs,
              child: _filteredLogs.isEmpty
                  ? const Center(child: Text('No activity yet'))
                  : ListView.separated(
                      itemCount: _filteredLogs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                      itemBuilder: (ctx, i) {
                        final log = _filteredLogs[i];
                        final color = _entityColor(log.entityType);
                        return ListTile(
                          leading: Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(color: color.withAlpha(25), shape: BoxShape.circle),
                            child: Icon(_entityIcon(log.entityType), color: color, size: 20),
                          ),
                          title: Text(log.action, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                          subtitle: Text(
                            '${log.actorName} â€¢ ${timeAgo(log.timestamp)}',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(8)),
                            child: Text(enumLabel(log.entityType.name), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  Color _entityColor(ActivityEntityType t) {
    switch (t) {
      case ActivityEntityType.task: return Colors.blue;
      case ActivityEntityType.inventory: return Colors.green;
      case ActivityEntityType.vehicle: return Colors.orange;
      case ActivityEntityType.worker: return Colors.purple;
      case ActivityEntityType.user: return Colors.teal;
      case ActivityEntityType.zone: return Colors.brown;
      case ActivityEntityType.other: return Colors.grey;
    }
  }

  IconData _entityIcon(ActivityEntityType t) {
    switch (t) {
      case ActivityEntityType.task: return Icons.task_rounded;
      case ActivityEntityType.inventory: return Icons.inventory_2_rounded;
      case ActivityEntityType.vehicle: return Icons.local_shipping_rounded;
      case ActivityEntityType.worker: return Icons.person_rounded;
      case ActivityEntityType.user: return Icons.manage_accounts_rounded;
      case ActivityEntityType.zone: return Icons.location_on_rounded;
      case ActivityEntityType.other: return Icons.info_rounded;
    }
  }
}
