import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/screens/notifications_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/worker_item_locator_screen.dart';
import 'package:waresphere/screens/worker_zones_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/notification_badge.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Worker main shell — 6 tabs: Home, Tasks, Find Item, Zones, Chat, Profile.
class WorkerDashboard extends StatefulWidget {
  const WorkerDashboard({super.key});
  @override
  State<WorkerDashboard> createState() => _WorkerDashboardState();
}

class _WorkerDashboardState extends State<WorkerDashboard> {
  int _selectedIndex = 0;
  // Store provider refs — NEVER call context.read() inside dispose().
  TaskProvider? _taskProvider;
  InventoryProvider? _invProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _taskProvider = context.read<TaskProvider>();
      _invProvider = context.read<InventoryProvider>();
      _loadData();
      _taskProvider?.startPolling(intervalSeconds: 5);
      _invProvider?.startPolling(intervalSeconds: 10);
    });
  }

  @override
  void dispose() {
    _taskProvider?.stopPolling();
    _invProvider?.stopPolling();
    super.dispose();
  }

  Future<void> _loadData() async {
    final auth = context.read<AuthProvider>();
    final userId = auth.currentUser?.id ?? '';
    await Future.wait([
      context.read<TaskProvider>().loadTasks(),
      context.read<NotificationProvider>().loadNotifications(userId),
      context.read<ZoneProvider>().loadZones(),
      context.read<InventoryProvider>().loadProducts(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final chatProv = context.watch<ChatProvider>();
    final userId = auth.currentUser?.id ?? '';
    final adminPartner = chatProv.resolveAdminPartner();
    final unreadChatCount = chatProv.totalUnreadCount;

    final Widget chatTab;
    if (userId.isEmpty || (chatProv.isLoading && adminPartner == null)) {
      chatTab = Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Chat')),
        body: const Center(child: CircularProgressIndicator()),
      );
    } else if (adminPartner == null) {
      chatTab = Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Chat')),
        body: const EmptyState(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Admin Chat Unavailable',
          subtitle: 'No active admin account available for direct messaging.',
        ),
      );
    } else {
      chatTab = ChatScreen(
        conversationId: ChatConversation.directConversationId(userId, adminPartner.id),
        recipientId: adminPartner.id,
        recipientName: adminPartner.name,
        isActive: _selectedIndex == 4,
      );
    }

    return WillPopScope(
      onWillPop: () async {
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
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            _WorkerHome(
              onSelectTab: (i) => setState(() => _selectedIndex = i),
            ),
            const _MyTasksTab(),
            const WorkerItemLocatorScreen(),
            const WorkerZonesScreen(),
            chatTab,
            const ProfileScreen(embedded: true),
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
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              animationDuration: const Duration(milliseconds: 240),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.task_outlined),
                  selectedIcon: Icon(Icons.task_rounded),
                  label: 'Tasks',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.search_rounded),
                  selectedIcon: Icon(Icons.search_rounded),
                  label: 'Find Item',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: 'Zones',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unreadChatCount > 0,
                    backgroundColor: WareSphereColors.error,
                    textColor: Colors.white,
                    label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
                    child: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unreadChatCount > 0,
                    backgroundColor: WareSphereColors.error,
                    textColor: Colors.white,
                    label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
                    child: const Icon(Icons.chat_bubble_rounded),
                  ),
                  label: 'Chat',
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

class _WorkerHome extends StatelessWidget {
  final ValueChanged<int> onSelectTab;
  const _WorkerHome({required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final notifProv = context.watch<NotificationProvider>();
    final user = auth.currentUser;

    final myTasks = taskProv.getTasksForWorker(user?.id ?? '');
    final pending = myTasks.where((t) => t.status == TaskStatus.pending).length;
    final inProgress =
        myTasks.where((t) => t.status == TaskStatus.inProgress).length;
    final completed =
        myTasks.where((t) => t.status == TaskStatus.completed).length;
    final activeTasks = myTasks
        .where((t) =>
            t.status != TaskStatus.completed && t.status != TaskStatus.cancelled)
        .toList();
    final completionPct =
        myTasks.isEmpty ? 0 : ((completed / myTasks.length) * 100).round();
    final firstName = (user?.name ?? 'Worker').trim().split(RegExp(r'\s+')).first;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            WmsAvatar(name: user?.name ?? 'Worker', radius: 16),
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
            count: notifProv.unreadCount,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh tasks',
            onPressed: taskProv.loadTasks,
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: taskProv.loadTasks,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              // Personalized hero banner
              WmsHeroBanner(
                title: 'Good ${_greeting()}, $firstName',
                subtitle: pending > 0
                    ? '$inProgress in progress • $pending pending'
                    : (inProgress > 0
                        ? '$inProgress task${inProgress == 1 ? '' : 's'} in progress'
                        : 'All assigned tasks completed'),
                metrics: [
                  WmsHeroMetric(
                    value: '$completionPct%',
                    label: 'Completion',
                  ),
                  WmsHeroMetric(
                    value: '${activeTasks.length}',
                    label: 'Active',
                    valueColor: Colors.white,
                  ),
                  WmsHeroMetric(
                    value: '$completed',
                    label: 'Completed',
                    valueColor: const Color(0xFF4CC4A6),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // 3 summary KPI tiles
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      'Pending',
                      '$pending',
                      WareSphereColors.mustardHover,
                      Icons.pending_actions_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      'In Progress',
                      '$inProgress',
                      WareSphereColors.info,
                      Icons.timelapse_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      'Done',
                      '$completed',
                      WareSphereColors.success,
                      Icons.check_circle_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Worker shortcuts
              Row(
                children: [
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.search_rounded,
                      label: 'Find Item',
                      onTap: () => onSelectTab(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.grid_view_rounded,
                      label: 'Zones',
                      onTap: () => onSelectTab(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: WmsQuickActionTile(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'Admin Chat',
                      onTap: () => onSelectTab(4),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Progress chart
              const WmsSectionHeader(title: 'My Progress'),
              const SizedBox(height: 10),
              if (taskProv.isLoading && myTasks.isEmpty)
                const _ProgressStateCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                      SizedBox(width: 12),
                      Text('Loading task progress...'),
                    ],
                  ),
                )
              else if (taskProv.error != null && myTasks.isEmpty)
                _ProgressStateCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          taskProv.error!,
                          style: TextStyle(color: theme.colorScheme.error),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: taskProv.loadTasks,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (pending == 0 && inProgress == 0 && completed == 0)
                _ProgressStateCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.pie_chart_outline_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'No assigned tasks yet',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                )
              else
                _ProgressChart(
                  pending: pending,
                  inProgress: inProgress,
                  completed: completed,
                ),

              const SizedBox(height: 20),

              // Active tasks
              WmsSectionHeader(
                title: 'Active Tasks',
                actionLabel: 'All Tasks',
                onAction: () => onSelectTab(1),
              ),
              const SizedBox(height: 10),
              if (activeTasks.isEmpty)
                const WmsSurfaceCard(
                  child: EmptyState(
                    icon: Icons.task_alt_rounded,
                    title: 'No active tasks',
                    subtitle: 'Check with your manager for new assignments.',
                  ),
                )
              else
                ...activeTasks.take(5).map(
                      (task) => TaskCard(
                        task: task,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TaskDetailScreen(taskId: task.id),
                          ),
                        ),
                        onStart: task.status == TaskStatus.pending
                            ? () => context.read<TaskProvider>().updateTaskStatus(
                                  task.id,
                                  TaskStatus.inProgress,
                                  actorId: user?.id,
                                  actorName: user?.name,
                                )
                            : null,
                        onComplete: task.status == TaskStatus.inProgress
                            ? () => context.read<TaskProvider>().updateTaskStatus(
                                  task.id,
                                  TaskStatus.completed,
                                  actorId: user?.id,
                                  actorName: user?.name,
                                )
                            : null,
                      ),
                    ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'morning';
    if (h < 17) return 'afternoon';
    return 'evening';
  }
}

class _MyTasksTab extends StatelessWidget {
  const _MyTasksTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final user = auth.currentUser;
    final myTasks = taskProv.getTasksForWorker(user?.id ?? '');

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('My Tasks'),
          bottom: TabBar(
            indicatorColor: WareSphereColors.mustard,
            labelColor: theme.colorScheme.onSurface,
            unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
            tabs: const [
              Tab(text: 'Active'),
              Tab(text: 'Completed'),
              Tab(text: 'All'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TaskList(
              tasks: myTasks
                  .where((t) =>
                      t.status != TaskStatus.completed &&
                      t.status != TaskStatus.cancelled)
                  .toList(),
              user: user,
            ),
            _TaskList(
              tasks: myTasks
                  .where((t) => t.status == TaskStatus.completed)
                  .toList(),
              user: user,
            ),
            _TaskList(tasks: myTasks, user: user),
          ],
        ),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  final List<Task> tasks;
  final dynamic user;
  const _TaskList({required this.tasks, this.user});

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const EmptyState(
        icon: Icons.assignment_turned_in_rounded,
        title: 'No tasks here',
        subtitle: 'Nothing to show in this category',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (ctx, i) {
        final task = tasks[i];
        return TaskCard(
          task: task,
          onTap: () => Navigator.push(
            ctx,
            MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: task.id)),
          ),
          onStart: task.status == TaskStatus.pending
              ? () => ctx.read<TaskProvider>().updateTaskStatus(
                    task.id,
                    TaskStatus.inProgress,
                    actorId: user?.id,
                    actorName: user?.name,
                  )
              : null,
          onComplete: task.status == TaskStatus.inProgress
              ? () => ctx.read<TaskProvider>().updateTaskStatus(
                    task.id,
                    TaskStatus.completed,
                    actorId: user?.id,
                    actorName: user?.name,
                  )
              : null,
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _StatCard(this.label, this.value, this.color, this.icon);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WmsSurfaceCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      radius: 16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withAlpha(24),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ProgressStateCard extends StatelessWidget {
  final Widget child;
  const _ProgressStateCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return WmsSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: SizedBox(
        height: 68,
        child: Center(child: child),
      ),
    );
  }
}

class _ProgressChart extends StatelessWidget {
  final int pending;
  final int inProgress;
  final int completed;

  const _ProgressChart({
    required this.pending,
    required this.inProgress,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    final total = pending + inProgress + completed;
    final pct = total == 0 ? 0 : ((completed / total) * 100).round();

    return WmsSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        height: 132,
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sections: [
                        if (completed > 0)
                          PieChartSectionData(
                            color: WareSphereColors.success,
                            value: completed.toDouble(),
                            title: '$completed',
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                            radius: 30,
                          ),
                        if (inProgress > 0)
                          PieChartSectionData(
                            color: WareSphereColors.info,
                            value: inProgress.toDouble(),
                            title: '$inProgress',
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                            radius: 30,
                          ),
                        if (pending > 0)
                          PieChartSectionData(
                            color: WareSphereColors.mustard,
                            value: pending.toDouble(),
                            title: '$pending',
                            titleStyle: const TextStyle(
                              color: WareSphereColors.charcoal,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                            radius: 30,
                          ),
                      ],
                      centerSpaceRadius: 24,
                      sectionsSpace: 2,
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Legend(WareSphereColors.success, 'Completed ($completed)'),
                  _Legend(WareSphereColors.info, 'In Progress ($inProgress)'),
                  _Legend(WareSphereColors.mustard, 'Pending ($pending)'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend(this.color, this.label);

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
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
}
