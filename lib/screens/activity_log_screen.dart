import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin activity log screen — live Firestore audit trail of warehouse activity.
class ActivityLogScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onMenuPressed;

  const ActivityLogScreen({
    super.key,
    this.embedded = false,
    this.onMenuPressed,
  });

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  static const Object _allFilter = Object();
  ActivityEntityType? _filterType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logProv = context.watch<ActivityLogProvider>();
    final logs = _filterType == null
        ? logProv.logs
        : logProv.logs.where((l) => l.entityType == _filterType).toList();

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
        title: const Text('Activity Log'),
        actions: [
          PopupMenuButton<Object>(
            icon: const Icon(Icons.filter_list_rounded),
            tooltip: 'Filter Activity',
            initialValue: _filterType ?? _allFilter,
            onSelected: (v) => setState(() {
              _filterType =
                  identical(v, _allFilter) ? null : v as ActivityEntityType;
            }),
            itemBuilder: (_) => [
              const PopupMenuItem<Object>(
                value: _allFilter,
                child: Text('All'),
              ),
              ...ActivityEntityType.values.map(
                (t) => PopupMenuItem<Object>(
                  value: t,
                  child: Text(enumLabel(t.name)),
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: logProv.loadLogs,
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _filterType == null,
                    onSelected: (_) => setState(() => _filterType = null),
                  ),
                  const SizedBox(width: 8),
                  for (final type in [
                    ActivityEntityType.task,
                    ActivityEntityType.inventory,
                    ActivityEntityType.vehicle,
                    ActivityEntityType.worker,
                    ActivityEntityType.zone,
                  ]) ...[
                    ChoiceChip(
                      label: Text(enumLabel(type.name)),
                      selected: _filterType == type,
                      onSelected: (_) => setState(() => _filterType = type),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Expanded(
              child: logProv.isLoading && logProv.logs.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: const [
                        WmsSkeletonBox(height: 74, radius: 16),
                        SizedBox(height: 10),
                        WmsSkeletonBox(height: 74, radius: 16),
                        SizedBox(height: 10),
                        WmsSkeletonBox(height: 74, radius: 16),
                      ],
                    )
                  : logProv.error != null && logProv.logs.isEmpty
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
                                Text(logProv.error!, textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  onPressed: logProv.loadLogs,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : logs.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 96),
                                EmptyState(
                                  icon: Icons.history_toggle_off_rounded,
                                  title: 'No activity yet',
                                  subtitle:
                                      'Audit events will appear here as operations occur.',
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: logs.length,
                              itemBuilder: (ctx, i) {
                                final log = logs[i];
                                final color = _entityColor(log.entityType);
                                final subtitleParts = <String>[
                                  log.actorName,
                                  if (log.taskId != null &&
                                      log.taskId!.isNotEmpty)
                                    'Task ${log.taskId}',
                                  timeAgo(log.timestamp),
                                ];
                                return WmsSurfaceCard(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: color.withAlpha(24),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          _entityIcon(log.entityType),
                                          color: color,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              log.action,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              subtitleParts.join(' • '),
                                              style: theme.textTheme.bodySmall,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      WmsStatusPill(
                                        label: enumLabel(log.entityType.name),
                                        backgroundColor: color.withAlpha(22),
                                        foregroundColor: color,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Color _entityColor(ActivityEntityType t) {
    switch (t) {
      case ActivityEntityType.task:
        return WareSphereColors.info;
      case ActivityEntityType.inventory:
        return WareSphereColors.success;
      case ActivityEntityType.vehicle:
        return WareSphereColors.mustardHover;
      case ActivityEntityType.worker:
        return WareSphereColors.charcoal;
      case ActivityEntityType.user:
        return WareSphereColors.success;
      case ActivityEntityType.zone:
        return WareSphereColors.warning;
      case ActivityEntityType.other:
        return WareSphereColors.secondaryText;
    }
  }

  IconData _entityIcon(ActivityEntityType t) {
    switch (t) {
      case ActivityEntityType.task:
        return Icons.task_rounded;
      case ActivityEntityType.inventory:
        return Icons.inventory_2_rounded;
      case ActivityEntityType.vehicle:
        return Icons.local_shipping_rounded;
      case ActivityEntityType.worker:
        return Icons.person_rounded;
      case ActivityEntityType.user:
        return Icons.manage_accounts_rounded;
      case ActivityEntityType.zone:
        return Icons.location_on_rounded;
      case ActivityEntityType.other:
        return Icons.info_rounded;
    }
  }
}
