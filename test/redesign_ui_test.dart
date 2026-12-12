import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/worker_presence.dart';
import 'package:waresphere/models/zone.dart';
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
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/admin_dashboard.dart';
import 'package:waresphere/screens/admin_workers_screen.dart';
import 'package:waresphere/screens/analytics_screen.dart';
import 'package:waresphere/screens/employee_monitor_screen.dart';
import 'package:waresphere/screens/inventory_screen.dart';
import 'package:waresphere/screens/profile_screen.dart';
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/wms_drawer.dart';

class _StubAuthProvider extends ChangeNotifier implements AuthProvider {
  final User _user;
  _StubAuthProvider(this._user);

  @override
  User? get currentUser => _user;

  @override
  User? get profileUser => _user;

  @override
  bool get isLoggedIn => true;

  @override
  bool get isAdmin => _user.role == UserRole.admin;

  @override
  String? get linkedPhoneNumber => _user.phone;

  @override
  bool get hasLinkedPhone => (_user.phone?.isNotEmpty ?? false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubTaskProvider extends TaskProvider {
  final List<Task> _items;
  _StubTaskProvider(this._items);

  @override
  List<Task> get allTasks => _items;

  @override
  List<Task> get tasks => _items;

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  Future<void> loadTasks() async {}

  @override
  void startPolling({int intervalSeconds = 5}) {}

  @override
  void stopPolling() {}
}

class _StubInventoryProvider extends InventoryProvider {
  final List<Product> _items;
  _StubInventoryProvider(this._items);

  @override
  List<Product> get allProducts => _items;

  @override
  List<Product> get products => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadProducts() async {}
}

class _StubWorkerProvider extends WorkerProvider {
  @override
  Future<void> loadWorkers() async {}
}

class _StubVehicleProvider extends VehicleProvider {
  @override
  List<Vehicle> get vehicles => const [];

  @override
  Future<void> loadVehicles() async {}
}

class _StubInboundProvider extends InboundProvider {
  @override
  List<InboundOrder> get orders => const [];

  @override
  Future<void> loadOrders() async {}
}

class _StubOutboundProvider extends OutboundProvider {
  @override
  List<OutboundOrder> get orders => const [];

  @override
  Future<void> loadOrders() async {}
}

class _StubAdminWorkersProvider extends AdminWorkersProvider {
  final List<User> _users;
  _StubAdminWorkersProvider(this._users);

  @override
  List<User> get allWorkers => _users;

  @override
  List<User> get activeWorkers =>
      _users.where((u) => u.status == AccountStatus.active).toList();

  @override
  List<User> get pendingWorkers =>
      _users.where((u) => u.status == AccountStatus.pending).toList();

  @override
  List<User> get inactiveWorkers =>
      _users.where((u) => u.status == AccountStatus.inactive).toList();

  @override
  bool get isLoading => false;

  @override
  Future<void> loadWorkers() async {}
}

class _StubActivityLogProvider extends ActivityLogProvider {
  @override
  List<ActivityLog> get logs => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadLogs() async {}
}

class _StubPresenceProvider extends PresenceProvider {
  final Set<String> onlineIds;
  _StubPresenceProvider({this.onlineIds = const {}});

  @override
  Map<String, WorkerPresence> get presenceByWorker => const {};

  @override
  bool isWorkerActiveNow(String workerUid) => onlineIds.contains(workerUid);

  @override
  Future<void> loadPresence() async {}
}

class _StubZoneProvider extends ZoneProvider {
  @override
  List<Zone> get zones => const [];

  @override
  Future<void> loadZones() async {}
}

class _StubNotificationProvider extends NotificationProvider {
  @override
  List<AppNotification> get notifications => const [];

  @override
  Future<void> loadNotifications(String userId) async {}
}

class _StubChatProvider extends ChatProvider {
  @override
  int get totalUnreadCount => 0;

  @override
  List<User> get partners => const [];

  @override
  bool get isLoading => false;
}

class _StubApiReportsProvider extends ApiReportsProvider {
  int overviewCalls = 0;

  @override
  bool get isApiConnected => true;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadOverview() async {
    overviewCalls++;
  }
}

void main() {
  test('Phase 1 design system tokens and helpers are clean without mojibake', () {
    expect(WareSphereColors.mustard, const Color(0xFFD4A843));
    expect(WareSphereColors.charcoal, const Color(0xFF202B3C));
    expect(WareSphereColors.softMustard, const Color(0xFFFAF1D9));
    expect(WareSphereColors.appBackground, const Color(0xFFF7F8FA));
    expect(WareSphereColors.cardBackground, const Color(0xFFFFFFFF));
    expect(WareSphereColors.secondaryText, const Color(0xFF64748B));
    expect(WareSphereColors.success, const Color(0xFF23856D));
    expect(WareSphereColors.error, const Color(0xFFC74747));
    expect(WareSphereSpacing.xs, 8.0);
    expect(WareSphereSpacing.sm, 12.0);
    expect(WareSphereSpacing.md, 16.0);
    expect(WareSphereSpacing.lg, 20.0);
    expect(WareSphereSpacing.xl, 24.0);
    expect(WareSphereRadius.card, inInclusiveRange(16.0, 20.0));

    expect(formatCurrency(125.5), '\u20B9125.50');
    expect(initials(''), '?');
    expect(initials('  Ravi   Kumar  '), 'RK');
  });

  testWidgets('AdminDashboard renders 6 bottom nav destinations without overflow on 360px phone and navigates tabs', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final admin = User(
      id: 'admin1',
      email: 'admin@waresphere.test',
      name: 'Very Long Administrator Name For Truncation Check',
      role: UserRole.admin,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );
    final worker = User(
      id: 'w1',
      email: 'worker.with.very.long.email@company-warehouse.test',
      name: 'Alice Worker',
      role: UserRole.worker,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );
    final task = Task(
      id: 't1',
      title: 'Verify Pallet Integrity',
      description: 'Inspect inbound shipment',
      type: TaskType.audit,
      priority: TaskPriority.high,
      status: TaskStatus.completed,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: now.add(const Duration(hours: 2)),
      completedDate: now,
      createdAt: now,
      progressPercent: 100,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<TaskProvider>.value(value: _StubTaskProvider([task])),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider(const [])),
          ChangeNotifierProvider<WorkerProvider>.value(value: _StubWorkerProvider()),
          ChangeNotifierProvider<VehicleProvider>.value(value: _StubVehicleProvider()),
          ChangeNotifierProvider<InboundProvider>.value(value: _StubInboundProvider()),
          ChangeNotifierProvider<OutboundProvider>.value(value: _StubOutboundProvider()),
          ChangeNotifierProvider<AdminWorkersProvider>.value(value: _StubAdminWorkersProvider([worker])),
          ChangeNotifierProvider<ActivityLogProvider>.value(value: _StubActivityLogProvider()),
          ChangeNotifierProvider<PresenceProvider>.value(value: _StubPresenceProvider()),
          ChangeNotifierProvider<ZoneProvider>.value(value: _StubZoneProvider()),
          ChangeNotifierProvider<NotificationProvider>.value(value: _StubNotificationProvider()),
          ChangeNotifierProvider<ChatProvider>.value(value: _StubChatProvider()),
        ],
        child: const MaterialApp(home: AdminDashboard()),
      ),
    );
    await tester.pumpAndSettle();

    // All 6 destinations rendered cleanly
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Employees'), findsOneWidget);
    expect(find.text('Analytics'), findsNWidgets(2)); // Hero CTA + BottomNav
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Operations Command'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);

    // Tap Analytics destination -> shows real completion % and time filters
    await tester.tap(find.text('Analytics').last);
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('7 Days'), findsOneWidget);
    expect(find.text('30 Days'), findsOneWidget);
    expect(find.text('All Time'), findsOneWidget);
    expect(find.text('Daily Completion Trend'), findsOneWidget);
    expect(find.text('Employee Productivity'), findsOneWidget);
    expect(find.text('Worker Presence Statistics'), findsOneWidget);

    // Tap Profile destination -> shows grouped profile sections
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('ACCOUNT DETAILS'), findsOneWidget);
    expect(find.text('SECURITY & CREDENTIALS'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('SESSION'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('AnalyticsScreen filters by range and keeps zero fake trend points when empty', (tester) async {
    final now = DateTime.now();
    final oldTask = Task(
      id: 'old1',
      title: 'Old Completed Task',
      description: 'Historic audit',
      type: TaskType.audit,
      priority: TaskPriority.low,
      status: TaskStatus.completed,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: now.subtract(const Duration(days: 45)),
      completedDate: now.subtract(const Duration(days: 45)),
      createdAt: now.subtract(const Duration(days: 46)),
      progressPercent: 100,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: _StubTaskProvider([oldTask])),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider(const [])),
          ChangeNotifierProvider<AdminWorkersProvider>.value(value: _StubAdminWorkersProvider(const [])),
          ChangeNotifierProvider<PresenceProvider>.value(value: _StubPresenceProvider()),
        ],
        child: const MaterialApp(home: AnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // All Time includes the 45-day-old task (100% completion)
    expect(find.text('100%'), findsNWidgets(2)); // KPI + Doughnut centre

    // Filtering to Today excludes the 45-day-old task cleanly without fabricating trend data
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('No tasks yet'), findsOneWidget);
    expect(find.text('No completed tasks in period'), findsOneWidget);
  });

  testWidgets('AdminDashboard omits REST API status banner while preserving loadOverview, and WmsDrawer removes bottom-nav duplicates', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final admin = User(
      id: 'admin1',
      email: 'admin@waresphere.test',
      name: 'Alice Admin',
      role: UserRole.admin,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );
    final apiProv = _StubApiReportsProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<TaskProvider>.value(value: _StubTaskProvider(const [])),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider(const [])),
          ChangeNotifierProvider<WorkerProvider>.value(value: _StubWorkerProvider()),
          ChangeNotifierProvider<VehicleProvider>.value(value: _StubVehicleProvider()),
          ChangeNotifierProvider<InboundProvider>.value(value: _StubInboundProvider()),
          ChangeNotifierProvider<OutboundProvider>.value(value: _StubOutboundProvider()),
          ChangeNotifierProvider<AdminWorkersProvider>.value(value: _StubAdminWorkersProvider(const [])),
          ChangeNotifierProvider<ActivityLogProvider>.value(value: _StubActivityLogProvider()),
          ChangeNotifierProvider<PresenceProvider>.value(value: _StubPresenceProvider()),
          ChangeNotifierProvider<ZoneProvider>.value(value: _StubZoneProvider()),
          ChangeNotifierProvider<NotificationProvider>.value(value: _StubNotificationProvider()),
          ChangeNotifierProvider<ChatProvider>.value(value: _StubChatProvider()),
          ChangeNotifierProvider<ApiReportsProvider>.value(value: apiProv),
        ],
        child: const MaterialApp(home: AdminDashboard()),
      ),
    );
    await tester.pumpAndSettle();

    // Background API refresh still runs, without rendering _ApiStatusBanner on Home
    expect(apiProv.overviewCalls, greaterThanOrEqualTo(1));
    expect(find.textContaining('REST API'), findsNothing);

    // Open drawer and confirm only operational destinations + theme toggle + Logout appear
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();

    final drawer = find.byType(WmsDrawer);
    expect(drawer, findsOneWidget);
    for (final kept in ['Tasks', 'Inventory', 'Zones', 'Vehicles', 'Inbound', 'Outbound', 'Workers', 'Light Mode', 'Logout']) {
      expect(find.descendant(of: drawer, matching: find.text(kept)), findsOneWidget);
    }
    for (final removed in ['Dashboard', 'Employees', 'Analytics', 'Activity Log', 'Messages', 'Profile']) {
      expect(find.descendant(of: drawer, matching: find.text(removed)), findsNothing);
    }

    // Drawer item index mapping navigates to AdminWorkersScreen cleanly
    await tester.ensureVisible(find.descendant(of: drawer, matching: find.text('Workers')));
    await tester.tap(find.descendant(of: drawer, matching: find.text('Workers')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminWorkersScreen), findsOneWidget);
  });

  testWidgets('Warehouse Overview header replaces greeting, excludes completed/cancelled from overdue, hides empty attention card, and navigates with filters', (tester) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final todayDateLabel = DateFormat('EEEE, d MMM yyyy').format(now);
    final admin = User(
      id: 'admin1',
      email: 'admin@waresphere.test',
      name: 'Alice Admin',
      role: UserRole.admin,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );

    // 1. Clean state: overdue == 0 (only past-due completed + cancelled), lowStock == 0, pending == 0
    final pastCompleted = Task(
      id: 't_done',
      title: 'Past Completed',
      description: 'Done long ago',
      type: TaskType.pick,
      priority: TaskPriority.medium,
      status: TaskStatus.completed,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: now.subtract(const Duration(days: 2)),
      completedDate: now.subtract(const Duration(days: 2)),
      createdAt: now.subtract(const Duration(days: 3)),
      progressPercent: 100,
    );
    final pastCancelled = Task(
      id: 't_cancelled',
      title: 'Past Cancelled',
      description: 'Cancelled order',
      type: TaskType.pick,
      priority: TaskPriority.low,
      status: TaskStatus.cancelled,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: now.subtract(const Duration(days: 1)),
      createdAt: now.subtract(const Duration(days: 2)),
      progressPercent: 0,
    );
    final okProduct = Product(
      id: 'p_ok',
      name: 'Healthy Stock Box',
      sku: 'SKU-OK',
      batchNumber: 'BATCH-OK',
      category: 'General',
      quantity: 20,
      minStockLevel: 5,
      zoneId: 'z1',
      unitPrice: 10,
      supplierId: 'sup1',
      createdAt: now,
    );
    final w1 = User(
      id: 'w1',
      email: 'w1@test.com',
      name: 'Online Worker',
      role: UserRole.worker,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );
    final w2 = User(
      id: 'w2',
      email: 'w2@test.com',
      name: 'Offline Worker',
      role: UserRole.worker,
      status: AccountStatus.active,
      isActive: true,
      createdAt: now,
    );

    expect(pastCompleted.isOverdue, isFalse);
    expect(pastCancelled.isOverdue, isFalse);

    Widget buildDashboard({
      required List<Task> tasks,
      required List<Product> products,
      required List<User> workers,
      required Set<String> onlineIds,
    }) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<TaskProvider>.value(value: _StubTaskProvider(tasks)),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider(products)),
          ChangeNotifierProvider<WorkerProvider>.value(value: _StubWorkerProvider()),
          ChangeNotifierProvider<VehicleProvider>.value(value: _StubVehicleProvider()),
          ChangeNotifierProvider<InboundProvider>.value(value: _StubInboundProvider()),
          ChangeNotifierProvider<OutboundProvider>.value(value: _StubOutboundProvider()),
          ChangeNotifierProvider<AdminWorkersProvider>.value(value: _StubAdminWorkersProvider(workers)),
          ChangeNotifierProvider<ActivityLogProvider>.value(value: _StubActivityLogProvider()),
          ChangeNotifierProvider<PresenceProvider>.value(value: _StubPresenceProvider(onlineIds: onlineIds)),
          ChangeNotifierProvider<ZoneProvider>.value(value: _StubZoneProvider()),
          ChangeNotifierProvider<NotificationProvider>.value(value: _StubNotificationProvider()),
          ChangeNotifierProvider<ChatProvider>.value(value: _StubChatProvider()),
        ],
        child: const MaterialApp(home: AdminDashboard()),
      );
    }

    await tester.pumpWidget(
      buildDashboard(
        tasks: [pastCompleted, pastCancelled],
        products: [okProduct],
        workers: [w1, w2],
        onlineIds: {'w1'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Warehouse Overview'), findsOneWidget);
    expect(find.text(todayDateLabel), findsOneWidget);
    expect(find.textContaining('Good '), findsNothing);
    expect(find.text("TODAY'S OPERATIONS"), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Needs Attention'), findsNothing);

    // 2. Active attention state: due today task, overdue pending task, low-stock product, pending worker
    final dueTodayTask = Task(
      id: 't_today',
      title: 'Pack Today Shipment',
      description: 'Due today',
      type: TaskType.pack,
      priority: TaskPriority.high,
      status: TaskStatus.pending,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: DateTime(now.year, now.month, now.day, 23, 55),
      createdAt: now,
    );
    final overdueTask = Task(
      id: 't_overdue',
      title: 'Overdue Audit',
      description: 'Still open past due',
      type: TaskType.audit,
      priority: TaskPriority.urgent,
      status: TaskStatus.inProgress,
      assignedWorkerId: 'w1',
      assignedWorkerIds: ['w1'],
      dueDate: now.subtract(const Duration(days: 1)),
      createdAt: now.subtract(const Duration(days: 2)),
    );
    final lowProduct = Product(
      id: 'p_low',
      name: 'Pallet Wrap',
      sku: 'SKU-LOW',
      batchNumber: 'BATCH-LOW',
      category: 'Packaging',
      quantity: 2,
      minStockLevel: 10,
      zoneId: 'z1',
      unitPrice: 12,
      supplierId: 'sup1',
      createdAt: now,
    );
    final pendingWorker = User(
      id: 'w3',
      email: 'pending@test.com',
      name: 'New Applicant',
      role: UserRole.worker,
      status: AccountStatus.pending,
      isActive: false,
      createdAt: now,
    );

    await tester.pumpWidget(
      buildDashboard(
        tasks: [pastCompleted, pastCancelled, dueTodayTask, overdueTask],
        products: [okProduct, lowProduct],
        workers: [w1, w2, pendingWorker],
        onlineIds: {'w1'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Needs Attention'), findsOneWidget);
    expect(find.text('1 overdue task'), findsOneWidget);
    expect(find.text('1 low-stock product'), findsOneWidget);
    expect(find.text('1 pending worker approval'), findsOneWidget);

    // Tap Overdue Tasks -> opens TasksScreen filtered to overdue tasks only
    await tester.tap(find.text('Overdue Tasks'));
    await tester.pumpAndSettle();
    expect(find.byType(TasksScreen), findsOneWidget);
    expect(find.text('Overdue Audit'), findsOneWidget);
    expect(find.text('Past Completed'), findsNothing);
    expect(find.text('Past Cancelled'), findsNothing);
    expect(find.text('Pack Today Shipment'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Due Today -> opens TasksScreen filtered to tasks due today
    await tester.tap(find.text('Due Today'));
    await tester.pumpAndSettle();
    expect(find.byType(TasksScreen), findsOneWidget);
    expect(find.text('Pack Today Shipment'), findsOneWidget);
    expect(find.text('Overdue Audit'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Low Stock -> opens InventoryScreen with Low Stock filter enabled
    await tester.tap(find.text('Low Stock'));
    await tester.pumpAndSettle();
    expect(find.byType(InventoryScreen), findsOneWidget);
    expect(find.text('Pallet Wrap'), findsOneWidget);
    expect(find.text('Healthy Stock Box'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap pending worker approvals attention item -> opens AdminWorkersScreen
    await tester.tap(find.text('1 pending worker approval'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminWorkersScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Online Workers -> switches to Employees tab
    await tester.tap(find.text('Online Workers'));
    await tester.pumpAndSettle();
    expect(find.byType(EmployeeMonitorScreen), findsOneWidget);
  });
}
