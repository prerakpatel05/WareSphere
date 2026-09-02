import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/screens/notifications_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/screens/worker_item_locator_screen.dart';
import 'package:waresphere/screens/worker_zones_screen.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/models/worker.dart';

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
    final auth = context.watch<AuthProvider>();
    final userId = auth.currentUser?.id ?? '';
    final chatConvId = 'global_$userId';

    return WillPopScope(
      onWillPop: () async {
        // Non-home tab → go to Home first (standard Android back behaviour)
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return false; // don't pop the route
        }
        // Home tab → confirm exit
        final exit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Exit WareSphere?'),
            content: const Text('Are you sure you want to exit?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Exit')),
            ],
          ),
        );
        return exit == true;
      },
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            const _WorkerHome(),
            const _MyTasksTab(),
            const WorkerItemLocatorScreen(),
            const WorkerZonesScreen(),
            ChatScreen(conversationId: chatConvId, recipientName: 'Admin'),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.task_outlined), selectedIcon: Icon(Icons.task_rounded), label: 'Tasks'),
            NavigationDestination(icon: Icon(Icons.search_rounded), selectedIcon: Icon(Icons.search_rounded), label: 'Find Item'),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Zones'),
            NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Worker Home
// ─────────────────────────────────────────────────────────────────────────────

class _WorkerHome extends StatelessWidget {
  const _WorkerHome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final user = auth.currentUser;

    final myTasks = taskProv.getTasksForWorker(user?.id ?? '');
    final pending = myTasks.where((t) => t.status == TaskStatus.pending).length;
    final inProgress = myTasks.where((t) => t.status == TaskStatus.inProgress).length;
    final completed = myTasks.where((t) => t.status == TaskStatus.completed).length;
    final activeTasks = myTasks.where((t) => t.status != TaskStatus.completed && t.status != TaskStatus.cancelled).toList();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('WareSphere', style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary)),
        actions: [
          IconButton(icon: const Icon(Icons.notifications_outlined), tooltip: 'Notifications',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: () => taskProv.loadTasks()),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: taskProv.loadTasks,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hero card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [theme.colorScheme.primary, theme.colorScheme.secondary], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Good ${_greeting()}, ${user?.name.split(' ').first ?? 'Worker'}! 👋',
                        style: TextStyle(color: theme.colorScheme.onPrimary.withAlpha(200), fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('$inProgress task${inProgress == 1 ? '' : 's'} in progress',
                        style: TextStyle(color: theme.colorScheme.onPrimary, fontSize: 19, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(pending > 0 ? '$pending pending' : 'All caught up! 🎉',
                        style: TextStyle(color: theme.colorScheme.onPrimary.withAlpha(200), fontSize: 13)),
                  ])),
                  Icon(Icons.warehouse_rounded, size: 52, color: theme.colorScheme.onPrimary.withAlpha(120)),
                ]),
              ),

              const SizedBox(height: 16),

              // Stats row — responsive, uses IntrinsicHeight to equalize card heights
              Row(children: [
                Expanded(child: _StatCard('Pending', '$pending', Colors.orange, Icons.pending_actions_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard('In Progress', '$inProgress', Colors.blue, Icons.timelapse_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard('Done', '$completed', Colors.green, Icons.check_circle_rounded)),
              ]),

              const SizedBox(height: 16),

              // Progress chart
              if (myTasks.isNotEmpty) ...[
                Text('My Progress', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                _ProgressChart(pending: pending, inProgress: inProgress, completed: completed, theme: theme),
                const SizedBox(height: 16),
              ],

              // Active tasks
              Text('Active Tasks', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (activeTasks.isEmpty)
                const EmptyState(icon: Icons.task_alt_rounded, title: 'No active tasks', subtitle: 'Check with your manager for new assignments')
              else
                ...activeTasks.take(5).map((task) => TaskCard(
                  task: task,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: task.id))),
                  onStart: task.status == TaskStatus.pending ? () => context.read<TaskProvider>().updateTaskStatus(task.id, TaskStatus.inProgress, actorId: user?.id, actorName: user?.name) : null,
                  onComplete: task.status == TaskStatus.inProgress ? () => context.read<TaskProvider>().updateTaskStatus(task.id, TaskStatus.completed, actorId: user?.id, actorName: user?.name) : null,
                )),

              const SizedBox(height: 16),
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

// ─────────────────────────────────────────────────────────────────────────────
// My Tasks Tab
// ─────────────────────────────────────────────────────────────────────────────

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
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('My Tasks'),
          bottom: const TabBar(tabs: [Tab(text: 'Active'), Tab(text: 'Completed'), Tab(text: 'All')]),
        ),
        body: TabBarView(children: [
          _TaskList(tasks: myTasks.where((t) => t.status != TaskStatus.completed && t.status != TaskStatus.cancelled).toList(), user: user),
          _TaskList(tasks: myTasks.where((t) => t.status == TaskStatus.completed).toList(), user: user),
          _TaskList(tasks: myTasks, user: user),
        ]),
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
    if (tasks.isEmpty) return const EmptyState(icon: Icons.assignment_turned_in_rounded, title: 'No tasks here', subtitle: 'Nothing to show in this category');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (ctx, i) {
        final task = tasks[i];
        return TaskCard(
          task: task,
          onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: task.id))),
          onStart: task.status == TaskStatus.pending ? () => ctx.read<TaskProvider>().updateTaskStatus(task.id, TaskStatus.inProgress, actorId: user?.id, actorName: user?.name) : null,
          onComplete: task.status == TaskStatus.inProgress ? () => ctx.read<TaskProvider>().updateTaskStatus(task.id, TaskStatus.completed, actorId: user?.id, actorName: user?.name) : null,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label, value;
  final Color color;
  final IconData icon;
  const _StatCard(this.label, this.value, this.color, this.icon);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(60))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.bold))),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(170)), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _ProgressChart extends StatelessWidget {
  final int pending, inProgress, completed;
  final ThemeData theme;
  const _ProgressChart({required this.pending, required this.inProgress, required this.completed, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: theme.colorScheme.shadow.withAlpha(20), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Row(children: [
        SizedBox(width: 100, child: PieChart(PieChartData(
          sections: [
            if (completed > 0) PieChartSectionData(color: Colors.green, value: completed.toDouble(), title: '$completed', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), radius: 38),
            if (inProgress > 0) PieChartSectionData(color: Colors.blue, value: inProgress.toDouble(), title: '$inProgress', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), radius: 38),
            if (pending > 0) PieChartSectionData(color: Colors.orange, value: pending.toDouble(), title: '$pending', titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), radius: 38),
            if (completed == 0 && inProgress == 0 && pending == 0) PieChartSectionData(color: Colors.grey.withAlpha(80), value: 1, title: '', radius: 38),
          ],
          centerSpaceRadius: 22,
          sectionsSpace: 2,
        ))),
        const SizedBox(width: 16),
        Flexible(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Legend(Colors.green, 'Completed ($completed)'),
          _Legend(Colors.blue, 'In Progress ($inProgress)'),
          _Legend(Colors.orange, 'Pending ($pending)'),
        ])),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend(this.color, this.label);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withAlpha(180)), overflow: TextOverflow.ellipsis)),
    ]),
  );
}