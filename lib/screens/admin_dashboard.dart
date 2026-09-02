import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/screens/inventory_screen.dart';
import 'package:waresphere/screens/vehicles_screen.dart';
import 'package:waresphere/screens/employee_monitor_screen.dart';
import 'package:waresphere/screens/analytics_screen.dart';
import 'package:waresphere/screens/activity_log_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/screens/notifications_screen.dart';
import 'package:waresphere/screens/admin_chat_list_screen.dart';
import 'package:waresphere/screens/zones_screen.dart';
import 'package:waresphere/widgets/stat_card.dart';
import 'package:waresphere/widgets/wms_drawer.dart';
import 'package:waresphere/widgets/notification_badge.dart';
import 'package:waresphere/widgets/task_card.dart';
import 'package:waresphere/screens/task_detail_screen.dart';

/// Admin main shell — NavigationDrawer + content pages.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // Store provider refs as fields — NEVER call context.read() inside dispose().
  // Using context in dispose() accesses InheritedElement during widget
  // tear-down, which can trigger '_dependents.isEmpty is not true'.
  TaskProvider? _taskProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    await Future.wait([
      context.read<TaskProvider>().loadTasks(),
      context.read<InventoryProvider>().loadProducts(),
      context.read<WorkerProvider>().loadWorkers(),
      context.read<VehicleProvider>().loadVehicles(),
      context.read<ZoneProvider>().loadZones(),
      context.read<NotificationProvider>().loadNotifications(auth.currentUser?.id ?? ''),
    ]);
  }

  // FIX: Each drawer item pushes its screen via Navigator.push().
  // This keeps the nav stack intact so the back button always returns here.
  // Previously, screens were embedded in _buildPage() causing double-AppBar
  // and no back arrow on inner screens.
  void _onDrawerItemSelected(int index) {
    Navigator.pop(context); // Close drawer first
    switch (index) {
      case 0: return; // Already on Dashboard home — do nothing
      case 1: Navigator.push(context, MaterialPageRoute(builder: (_) => const TasksScreen())); break;
      case 2: Navigator.push(context, MaterialPageRoute(builder: (_) => const InventoryScreen())); break;
      case 3: Navigator.push(context, MaterialPageRoute(builder: (_) => const ZonesScreen())); break;
      case 4: Navigator.push(context, MaterialPageRoute(builder: (_) => const VehiclesScreen())); break;
      case 5: Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeMonitorScreen())); break;
      case 6: Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsScreen())); break;
      case 7: Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityLogScreen())); break;
      case 8: Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminChatListScreen())); break;
      case 9: Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())); break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifProv = context.watch<NotificationProvider>();

    // PopScope prevents the Android back button from exiting the app
    // accidentally when the user is on the Dashboard home screen.
    return WillPopScope(
      onWillPop: () async {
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
        appBar: AppBar(
          title: const Text('WareSphere'),
          actions: [
            NotificationBadge(
              count: notifProv.unreadCount,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
          ],
        ),
        // Drawer index is always 0 (home) since we now use push navigation.
        drawer: WmsDrawer(selectedIndex: 0, onItemSelected: _onDrawerItemSelected),
        // Always show the home dashboard — sub-screens are pushed onto the stack.
        body: const _AdminHome(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dashboard Home (overflow-fixed)
// ─────────────────────────────────────────────────────────────────────────────

class _AdminHome extends StatelessWidget {
  const _AdminHome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final taskProv = context.watch<TaskProvider>();
    final invProv = context.watch<InventoryProvider>();
    final workerProv = context.watch<WorkerProvider>();
    final vehProv = context.watch<VehicleProvider>();
    final zoneProv = context.watch<ZoneProvider>();

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          taskProv.loadTasks(),
          invProv.loadProducts(),
          workerProv.loadWorkers(),
          vehProv.loadVehicles(),
          zoneProv.loadZones(),
        ]);
      },
      // FIX: SingleChildScrollView + Column is the correct overflow-proof pattern.
      // GridView uses shrinkWrap + NeverScrollableScrollPhysics so it doesn't
      // fight the outer scroll. childAspectRatio is MediaQuery-derived so cards
      // never exceed their allocated cell height.
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Greeting ──
            Text(
              'Good ${_greeting()}, ${auth.currentUser?.name.split(' ').first ?? 'Admin'}! 👋',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              "Here's your warehouse snapshot for today.",
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 20),

            // ── Stats Grid ──
            // FIX: Use MediaQuery width (available at build time, no LayoutBuilder needed).
            // childAspectRatio = width/(2 columns) / cardHeight ensures cards fit.
            _StatsGrid(
              invProv: invProv,
              workerProv: workerProv,
              vehProv: vehProv,
              taskProv: taskProv,
              zoneProv: zoneProv,
            ),

            const SizedBox(height: 24),

            // ── Recent Tasks ──
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(child: Text('Recent Tasks', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TasksScreen())),
                child: const Text('View all'),
              ),
            ]),
            const SizedBox(height: 8),

            if (taskProv.isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else if (taskProv.allTasks.isEmpty)
              const _EmptySection(icon: Icons.task_outlined, label: 'No tasks yet')
            else
              ...taskProv.allTasks.take(4).map((task) {
                final worker = workerProv.findById(task.assignedWorkerId);
                return TaskCard(
                  task: task,
                  workerName: worker?.name,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: task.id))),
                );
              }),

            const SizedBox(height: 24),

            // ── Low Stock Alert ──
            if (invProv.lowStockCount > 0) ...[
              Text('⚠️ Low Stock Alerts',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.error),
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              ...invProv.lowStockProducts.take(3).map((p) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: theme.colorScheme.errorContainer.withAlpha(60),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                      subtitle: Text('${p.quantity} remaining (min: ${p.minStockLevel})'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: theme.colorScheme.error, borderRadius: BorderRadius.circular(8)),
                        child: Text(p.sku, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  )),
            ],

            const SizedBox(height: 12),
          ],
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

/// Overflow-safe stats grid — uses MediaQuery width so no LayoutBuilder needed.
/// Each cell uses StatCard with FittedBox, so text never overflows the grid cell.
class _StatsGrid extends StatelessWidget {
  final InventoryProvider invProv;
  final WorkerProvider workerProv;
  final VehicleProvider vehProv;
  final TaskProvider taskProv;
  final ZoneProvider zoneProv;

  const _StatsGrid({
    required this.invProv,
    required this.workerProv,
    required this.vehProv,
    required this.taskProv,
    required this.zoneProv,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // FIX: derive childAspectRatio from actual screen width so cards are never
    // taller than the grid cell they occupy — the root cause of the overflow.
    final screenW = MediaQuery.sizeOf(context).width;
    // 2 columns, 12px spacing, 32px total horizontal padding
    final cellW = (screenW - 32 - 12) / 2;
    // Card height ≈ cellW * 0.9 gives a comfortable card without overflow
    final ratio = cellW / (cellW * 0.88);

    final cards = [
      StatCard(title: 'Products', value: '${invProv.allProducts.length}', subtitle: '${invProv.lowStockCount} low stock', icon: Icons.inventory_2_rounded, color: theme.colorScheme.primary),
      StatCard(title: 'Workers', value: '${workerProv.availableCount + workerProv.busyCount}', subtitle: '${workerProv.workers.length} total', icon: Icons.people_rounded, color: theme.colorScheme.secondary),
      StatCard(title: 'Vehicles', value: '${vehProv.availableCount}', subtitle: '${vehProv.inUseCount} in use', icon: Icons.local_shipping_rounded, color: theme.colorScheme.tertiary),
      StatCard(title: 'Pending Tasks', value: '${taskProv.pendingCount}', subtitle: '${taskProv.overdueCount} overdue', icon: Icons.assignment_late_rounded, color: theme.colorScheme.error),
      StatCard(title: 'Zones', value: '${zoneProv.zones.length}', subtitle: '${zoneProv.activeCount} active', icon: Icons.grid_view_rounded, color: Colors.teal),
      StatCard(title: 'In Progress', value: '${taskProv.inProgressCount}', subtitle: '${taskProv.completedCount} done today', icon: Icons.timelapse_rounded, color: Colors.deepPurple),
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
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.onSurface.withAlpha(60)),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withAlpha(120))),
          ]),
        ),
      );
}