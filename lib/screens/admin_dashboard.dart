import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/api_reports_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/inbound_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/outbound_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/activity_log_screen.dart';
import 'package:waresphere/screens/admin_chat_list_screen.dart';
import 'package:waresphere/screens/admin_workers_screen.dart';
import 'package:waresphere/screens/analytics_screen.dart';
import 'package:waresphere/screens/employee_monitor_screen.dart';
import 'package:waresphere/screens/inbound_screen.dart';
import 'package:waresphere/screens/inventory_screen.dart';
import 'package:waresphere/screens/notifications_screen.dart';
import 'package:waresphere/screens/outbound_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/screens/vehicles_screen.dart';
import 'package:waresphere/screens/zones_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/notification_badge.dart';
import 'package:waresphere/widgets/stat_card.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/wms_drawer.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin main shell — persistent 6-tab bottom navigation (`Home`, `Employees`,
/// `Analytics`, `Activity`, `Messages`, `Profile`) + operational side drawer.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;

  // Store provider refs — NEVER call context.read() inside dispose().
  TaskProvider? _taskProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _taskProvider = context.read<TaskProvider>();
      _loadAllData();
      _taskProvider?.startPolling();
    });
  }

  @override
  void dispose() {
    _taskProvider?.stopPolling();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    final auth = context.read<AuthProvider>();
    try {
      context.read<ApiReportsProvider>().loadOverview();
    } on ProviderNotFoundException catch (_) {}
    await Future.wait([
      context.read<TaskProvider>().loadTasks(),
      context.read<InventoryProvider>().loadProducts(),
      context.read<WorkerProvider>().loadWorkers(),
      context.read<VehicleProvider>().loadVehicles(),
      context.read<InboundProvider>().loadOrders(),
      context.read<OutboundProvider>().loadOrders(),
      context.read<AdminWorkersProvider>().loadWorkers(),
      context.read<ActivityLogProvider>().loadLogs(),
      context.read<PresenceProvider>().loadPresence(),
      context.read<ZoneProvider>().loadZones(),
      context.read<NotificationProvider>().loadNotifications(auth.currentUser?.id ?? ''),
    ]);
  }

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _selectTab(int tabIndex) {
    if (_selectedIndex == tabIndex) return;
    setState(() => _selectedIndex = tabIndex);
  }

  void _onDrawerItemSelected(int index) {
    Navigator.pop(context); // Close drawer first
    switch (index) {
      case 0:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const TasksScreen()));
        break;
      case 1:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const InventoryScreen()));
        break;
      case 2:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ZonesScreen()));
        break;
      case 3:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const VehiclesScreen()));
        break;
      case 4:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const InboundScreen()));
        break;
      case 5:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const OutboundScreen()));
        break;
      case 6:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminWorkersScreen()));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final chatProv = context.watch<ChatProvider>();
    final unreadChatCount = chatProv.totalUnreadCount;

    return WillPopScope(
      onWillPop: () async {
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          Navigator.of(context).pop();
          return false;
        }
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return false;
        }
        final exit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Exit WareSphere?'),
            content: const Text('Are you sure you want to exit?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Exit'),
              ),
            ],
          ),
        );
        return exit == true;
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: WmsDrawer(
          onItemSelected: _onDrawerItemSelected,
        ),
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            _AdminHome(
              onOpenDrawer: _openDrawer,
              onSelectTab: _selectTab,
            ),
            EmployeeMonitorScreen(
              embedded: true,
              onMenuPressed: _openDrawer,
            ),
            AnalyticsScreen(
              embedded: true,
              onMenuPressed: _openDrawer,
            ),
            ActivityLogScreen(
              embedded: true,
              onMenuPressed: _openDrawer,
            ),
            AdminChatListScreen(
              embedded: true,
              onMenuPressed: _openDrawer,
            ),
            ProfileScreen(
              embedded: true,
              onMenuPressed: _openDrawer,
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark
                    ? WareSphereColors.borderDark
                    : WareSphereColors.borderLight,
                width: 1,
              ),
            ),
          ),
          child: NavigationBarTheme(
            data: theme.navigationBarTheme.copyWith(
              labelTextStyle: MaterialStateProperty.resolveWith((states) {
                final selected = states.contains(MaterialState.selected);
                return theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  letterSpacing: -0.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? (isDark
                          ? WareSphereColors.mustard
                          : WareSphereColors.charcoal)
                      : (isDark
                          ? WareSphereColors.secondaryTextDark
                          : WareSphereColors.secondaryText),
                );
              }),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectTab,
              animationDuration: const Duration(milliseconds: 240),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'Employees',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded),
                  label: 'Analytics',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: 'Activity',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unreadChatCount > 0,
                    backgroundColor: WareSphereColors.error,
                    textColor: Colors.white,
                    label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
                    child: const Icon(Icons.forum_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unreadChatCount > 0,
                    backgroundColor: WareSphereColors.error,
                    textColor: Colors.white,
                    label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
                    child: const Icon(Icons.forum_rounded),
                  ),
                  label: 'Messages',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminHome extends StatelessWidget {
  final VoidCallback onOpenDrawer;
  final ValueChanged<int> onSelectTab;

  const _AdminHome({
    required this.onOpenDrawer,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final invProv = context.watch<InventoryProvider>();
    final workerProv = context.watch<WorkerProvider>();
    final vehProv = context.watch<VehicleProvider>();
    final zoneProv = context.watch<ZoneProvider>();
    final adminWorkersProv = context.watch<AdminWorkersProvider>();
    final activityProv = context.watch<ActivityLogProvider>();
    final presenceProv = context.watch<PresenceProvider>();
    final notifProv = context.watch<NotificationProvider>();
    final chatProv = context.watch<ChatProvider>();

    final user = auth.currentUser;
    final now = DateTime.now();
    final formattedDate = DateFormat('EEEE, d MMM yyyy').format(now);
    final allTasks = taskProv.allTasks;
    final completedCount =
        allTasks.where((t) => t.status == TaskStatus.completed).length;
    final completionRate =
        allTasks.isEmpty ? 0 : ((completedCount / allTasks.length) * 100).round();
    final dueTodayCount = allTasks.where((t) => t.isDueOn(now)).length;
    final overdueCount = allTasks.where((t) => t.isOverdue).length;
    final activeWorkers = adminWorkersProv.activeWorkers;
    final activeOnline =
        activeWorkers.where((w) => presenceProv.isWorkerActiveNow(w.id)).length;
    final lowStockCount = invProv.allProducts.where((p) => p.isLowStock).length;
    final pendingApprovalsCount = adminWorkersProv.pendingWorkers.length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          tooltip: 'Open navigation menu',
          onPressed: onOpenDrawer,
        ),
        title: Row(
          children: [
            WmsAvatar(name: user?.name ?? 'Admin', radius: 16),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'WareSphere',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          NotificationBadge(
            count: chatProv.totalUnreadCount,
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: 'Messages',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminChatListScreen()),
            ),
          ),
          NotificationBadge(
            count: notifProv.unreadCount,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ApiReportsProvider? apiProv;
          try {
            apiProv = context.read<ApiReportsProvider>();
          } on ProviderNotFoundException catch (_) {}
          await Future.wait([
            taskProv.loadTasks(),
            invProv.loadProducts(),
            adminWorkersProv.loadWorkers(),
            vehProv.loadVehicles(),
            zoneProv.loadZones(),
            activityProv.loadLogs(),
            presenceProv.loadPresence(),
            if (apiProv != null) apiProv.loadOverview(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warehouse Overview Header + Today's Operations + Needs Attention
              _WarehouseOverviewSection(
                formattedDate: formattedDate,
                dueTodayCount: dueTodayCount,
                overdueCount: overdueCount,
                activeOnline: activeOnline,
                totalActiveWorkers: activeWorkers.length,
                lowStockCount: lowStockCount,
                pendingApprovalsCount: pendingApprovalsCount,
                onSelectEmployeesTab: () => onSelectTab(1),
              ),
              const SizedBox(height: 16),

              // Charcoal Navy Hero Banner with muted gold accents
              WmsHeroBanner(
                title: 'Operations Command',
                subtitle:
                    '${allTasks.length} tracked tasks • ${invProv.allProducts.length} SKUs across ${zoneProv.zones.length} zones',
                trailing: InkWell(
                  onTap: () => onSelectTab(2),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: WareSphereColors.mustard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Analytics',
                      style: TextStyle(
                        color: WareSphereColors.charcoal,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                metrics: [
                  WmsHeroMetric(
                    value: '$completionRate%',
                    label: 'Completion',
                  ),
                  WmsHeroMetric(
                    value: '${taskProv.pendingCount + taskProv.inProgressCount}',
                    label: 'Open Tasks',
                    valueColor: Colors.white,
                  ),
                  WmsHeroMetric(
                    value: '$overdueCount',
                    label: 'Overdue',
                    valueColor: overdueCount > 0
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFF4CC4A6),
                  ),
                ],
              ),

              // Pending Worker Approvals Section
              if (adminWorkersProv.pendingWorkers.isNotEmpty) ...[
                const SizedBox(height: 16),
                WmsSurfaceCard(
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFF312918)
                      : WareSphereColors.softMustard,
                  borderColor: WareSphereColors.mustard.withAlpha(110),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminWorkersScreen(),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: WareSphereColors.mustard,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_add_alt_1_rounded,
                          color: WareSphereColors.charcoal,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${adminWorkersProv.pendingWorkers.length} Pending Worker Approval${adminWorkersProv.pendingWorkers.length == 1 ? '' : 's'}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Review newly registered accounts',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminWorkersScreen(),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text('Review'),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Quick Actions
              const WmsSectionHeader(title: 'Quick Actions'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.add_task_rounded,
                      label: 'New Task',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TasksScreen(openCreateOnLaunch: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.add_box_outlined,
                      label: 'Add SKU',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const InventoryScreen(openCreateOnLaunch: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.add_location_alt_outlined,
                      label: 'Add Zone',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ZonesScreen(openCreateOnLaunch: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.local_shipping_outlined,
                      label: 'Vehicle',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const VehiclesScreen(openCreateOnLaunch: true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              const WmsSectionHeader(title: 'Warehouse Snapshot'),
              const SizedBox(height: 12),
              _StatsGrid(
                invProv: invProv,
                adminWorkersProv: adminWorkersProv,
                vehProv: vehProv,
                taskProv: taskProv,
                zoneProv: zoneProv,
              ),

              const SizedBox(height: 24),

              // Recent Tasks
              WmsSectionHeader(
                title: 'Recent Tasks',
                actionLabel: 'View all',
                onAction: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TasksScreen()),
                ),
              ),
              const SizedBox(height: 10),

              if (taskProv.isLoading && allTasks.isEmpty)
                const Column(
                  children: [
                    WmsSkeletonBox(height: 108, radius: 18),
                    SizedBox(height: 10),
                    WmsSkeletonBox(height: 108, radius: 18),
                  ],
                )
              else if (allTasks.isEmpty)
                const _EmptySection(icon: Icons.task_outlined, label: 'No tasks yet')
              else
                ...allTasks.take(4).map((task) {
                  final workerName = taskProv.assigneeNameFor(
                    task,
                    fallbackName: workerProv.findById(task.assignedWorkerId)?.name,
                  );
                  return TaskCard(
                    task: task,
                    workerName: workerName,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TaskDetailScreen(taskId: task.id),
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 24),

              // Recent Activity Section
              WmsSectionHeader(
                title: 'Recent Activity',
                actionLabel: 'View all',
                onAction: () => onSelectTab(3),
              ),
              const SizedBox(height: 10),
              if (activityProv.logs.isEmpty)
                const _EmptySection(
                  icon: Icons.history_rounded,
                  label: 'No recent activity',
                )
              else
                WmsSurfaceCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < activityProv.logs.take(4).length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 56),
                        _RecentActivityRow(
                          log: activityProv.logs[i],
                          onTap: () => onSelectTab(3),
                        ),
                      ],
                    ],
                  ),
                ),

              // Low Stock Alert
              if (invProv.lowStockCount > 0) ...[
                const SizedBox(height: 24),
                WmsSectionHeader(
                  title: 'Low Stock Alerts',
                  actionLabel: 'Inventory',
                  onAction: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const InventoryScreen()),
                  ),
                ),
                const SizedBox(height: 10),
                ...invProv.lowStockProducts.take(3).map(
                      (p) => WmsSurfaceCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: WareSphereColors.error.withAlpha(14),
                        borderColor: WareSphereColors.error.withAlpha(70),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const InventoryScreen(),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: WareSphereColors.error,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${p.quantity} remaining (min: ${p.minStockLevel})',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            WmsStatusPill.error(label: p.sku),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WarehouseOverviewSection extends StatelessWidget {
  final String formattedDate;
  final int dueTodayCount;
  final int overdueCount;
  final int activeOnline;
  final int totalActiveWorkers;
  final int lowStockCount;
  final int pendingApprovalsCount;
  final VoidCallback onSelectEmployeesTab;

  const _WarehouseOverviewSection({
    required this.formattedDate,
    required this.dueTodayCount,
    required this.overdueCount,
    required this.activeOnline,
    required this.totalActiveWorkers,
    required this.lowStockCount,
    required this.pendingApprovalsCount,
    required this.onSelectEmployeesTab,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasAttention =
        overdueCount > 0 || lowStockCount > 0 || pendingApprovalsCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Modern Warehouse Overview Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Warehouse Overview',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedDate,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF312918)
                    : WareSphereColors.softMustard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: WareSphereColors.mustard.withAlpha(110),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: WareSphereColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Live',
                    style: TextStyle(
                      color: isDark
                          ? WareSphereColors.mustard
                          : WareSphereColors.charcoal,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Compact Today's Operations summary
        WmsSurfaceCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TODAY\'S OPERATIONS',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 0.7,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? WareSphereColors.secondaryTextDark
                      : WareSphereColors.secondaryText,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _TodayOpTile(
                      icon: Icons.today_rounded,
                      value: '$dueTodayCount',
                      label: 'Due Today',
                      accentColor: isDark
                          ? WareSphereColors.mustard
                          : WareSphereColors.charcoal,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const TasksScreen(filterDueToday: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TodayOpTile(
                      icon: Icons.schedule_rounded,
                      value: '$overdueCount',
                      label: 'Overdue Tasks',
                      accentColor: overdueCount > 0
                          ? WareSphereColors.error
                          : WareSphereColors.success,
                      highlightAlert: overdueCount > 0,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const TasksScreen(filterOverdue: true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _TodayOpTile(
                      icon: Icons.groups_rounded,
                      value: '$activeOnline/$totalActiveWorkers',
                      label: 'Online Workers',
                      accentColor: WareSphereColors.success,
                      onTap: onSelectEmployeesTab,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TodayOpTile(
                      icon: Icons.inventory_2_rounded,
                      value: '$lowStockCount',
                      label: 'Low Stock',
                      accentColor: lowStockCount > 0
                          ? WareSphereColors.error
                          : WareSphereColors.info,
                      highlightAlert: lowStockCount > 0,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const InventoryScreen(initialLowStockOnly: true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Conditional Needs Attention card
        if (hasAttention) ...[
          const SizedBox(height: 12),
          _NeedsAttentionCard(
            overdueCount: overdueCount,
            lowStockCount: lowStockCount,
            pendingApprovalsCount: pendingApprovalsCount,
          ),
        ],
      ],
    );
  }
}

class _TodayOpTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color accentColor;
  final bool highlightAlert;
  final VoidCallback onTap;

  const _TodayOpTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.accentColor,
    this.highlightAlert = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = highlightAlert
        ? WareSphereColors.error.withAlpha(isDark ? 34 : 18)
        : (isDark
            ? WareSphereColors.darkElevatedCard
            : WareSphereColors.appBackground);
    final borderColor = highlightAlert
        ? WareSphereColors.error.withAlpha(85)
        : (isDark
            ? WareSphereColors.borderDark
            : WareSphereColors.borderLight);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(isDark ? 42 : 24),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? WareSphereColors.secondaryTextDark
                            : WareSphereColors.secondaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NeedsAttentionCard extends StatelessWidget {
  final int overdueCount;
  final int lowStockCount;
  final int pendingApprovalsCount;

  const _NeedsAttentionCard({
    required this.overdueCount,
    required this.lowStockCount,
    required this.pendingApprovalsCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final items = <Widget>[];
    if (overdueCount > 0) {
      items.add(
        _AttentionRow(
          icon: Icons.schedule_rounded,
          color: WareSphereColors.error,
          label:
              '$overdueCount overdue task${overdueCount == 1 ? '' : 's'}',
          actionLabel: 'View',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const TasksScreen(filterOverdue: true),
            ),
          ),
        ),
      );
    }
    if (lowStockCount > 0) {
      items.add(
        _AttentionRow(
          icon: Icons.warning_amber_rounded,
          color: WareSphereColors.error,
          label:
              '$lowStockCount low-stock product${lowStockCount == 1 ? '' : 's'}',
          actionLabel: 'Restock',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const InventoryScreen(initialLowStockOnly: true),
            ),
          ),
        ),
      );
    }
    if (pendingApprovalsCount > 0) {
      items.add(
        _AttentionRow(
          icon: Icons.person_add_alt_1_rounded,
          color: isDark ? WareSphereColors.mustard : WareSphereColors.charcoal,
          label:
              '$pendingApprovalsCount pending worker approval${pendingApprovalsCount == 1 ? '' : 's'}',
          actionLabel: 'Review',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminWorkersScreen(
                initialFilter: AccountStatus.pending,
              ),
            ),
          ),
        ),
      );
    }

    return WmsSurfaceCard(
      color: isDark ? const Color(0xFF2B2418) : WareSphereColors.softMustard,
      borderColor: WareSphereColors.mustard.withAlpha(115),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_active_rounded,
                size: 16,
                color: WareSphereColors.mustardHover,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Needs Attention',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: WareSphereColors.mustard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${items.length}',
                  style: const TextStyle(
                    color: WareSphereColors.charcoal,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: WareSphereColors.mustard.withAlpha(55),
              ),
            items[i],
          ],
        ],
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String actionLabel;
  final VoidCallback onTap;

  const _AttentionRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              actionLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: theme.brightness == Brightness.dark
                    ? WareSphereColors.mustard
                    : WareSphereColors.charcoal,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: theme.brightness == Brightness.dark
                  ? WareSphereColors.mustard
                  : WareSphereColors.charcoal,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivityRow extends StatelessWidget {
  final ActivityLog log;
  final VoidCallback onTap;

  const _RecentActivityRow({
    required this.log,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: WareSphereColors.softMustard,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(
          Icons.bolt_rounded,
          color: WareSphereColors.charcoal,
          size: 18,
        ),
      ),
      title: Text(
        log.action,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${log.actorName} • ${timeAgo(log.timestamp)}',
        style: theme.textTheme.bodySmall,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 18),
    );
  }
}

/// Overflow-safe clickable 2-column stats grid.
class _StatsGrid extends StatelessWidget {
  final InventoryProvider invProv;
  final AdminWorkersProvider adminWorkersProv;
  final VehicleProvider vehProv;
  final TaskProvider taskProv;
  final ZoneProvider zoneProv;

  const _StatsGrid({
    required this.invProv,
    required this.adminWorkersProv,
    required this.vehProv,
    required this.taskProv,
    required this.zoneProv,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenW = MediaQuery.sizeOf(context).width;
    final cellW = (screenW - 32 - 12) / 2;
    final cardH = (cellW * 0.94).clamp(146.0, 182.0);
    final ratio = cellW / cardH;

    final cards = [
      StatCard(
        title: 'Products',
        value: '${invProv.allProducts.length}',
        subtitle: '${invProv.lowStockCount} low stock',
        icon: Icons.inventory_2_rounded,
        color: isDark ? WareSphereColors.mustard : WareSphereColors.charcoal,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const InventoryScreen()),
        ),
      ),
      StatCard(
        title: 'Workers',
        value: '${adminWorkersProv.activeWorkers.length}',
        subtitle: '${adminWorkersProv.allWorkers.length} total',
        icon: Icons.people_rounded,
        color: WareSphereColors.success,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdminWorkersScreen()),
        ),
      ),
      StatCard(
        title: 'Vehicles',
        value: '${vehProv.vehicles.length}',
        subtitle: '${vehProv.inUseCount} in use',
        icon: Icons.local_shipping_rounded,
        color: WareSphereColors.mustardHover,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VehiclesScreen()),
        ),
      ),
      StatCard(
        title: 'Pending Tasks',
        value: '${taskProv.pendingCount}',
        subtitle: '${taskProv.overdueCount} overdue',
        icon: Icons.assignment_late_rounded,
        color: WareSphereColors.error,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TasksScreen()),
        ),
      ),
      StatCard(
        title: 'Zones',
        value: '${zoneProv.zones.length}',
        subtitle: '${zoneProv.activeCount} active',
        icon: Icons.grid_view_rounded,
        color: WareSphereColors.info,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ZonesScreen()),
        ),
      ),
      StatCard(
        title: 'In Progress',
        value: '${taskProv.inProgressCount}',
        subtitle: '${taskProv.completedTodayCount} done today',
        icon: Icons.timelapse_rounded,
        color: WareSphereColors.mustardHover,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TasksScreen()),
        ),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: ratio,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
    );
  }
}

class _EmptySection extends StatelessWidget {
  final IconData icon;
  final String label;
  const _EmptySection({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: WmsSurfaceCard(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 36,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}
