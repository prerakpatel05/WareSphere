import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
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
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/stat_card.dart';

class _StubAuthProvider extends ChangeNotifier implements AuthProvider {
  final User _user;
  _StubAuthProvider(this._user);

  @override
  User? get currentUser => _user;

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

class _LiveInventoryProvider extends InventoryProvider {
  List<Product> _items;
  _LiveInventoryProvider(this._items);

  @override
  List<Product> get allProducts => _items;

  @override
  List<Product> get products => _items;

  @override
  List<Product> get lowStockProducts => _items.where((p) => p.isLowStock).toList();

  @override
  int get lowStockCount => lowStockProducts.length;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadProducts() async {}

  void setProducts(List<Product> next) {
    _items = next;
    notifyListeners();
  }
}

class _LiveAdminWorkersProvider extends AdminWorkersProvider {
  List<User> _items;
  _LiveAdminWorkersProvider(this._items);

  @override
  List<User> get allWorkers => _items;

  @override
  List<User> get pendingWorkers =>
      _items.where((w) => w.status == AccountStatus.pending).toList();

  @override
  List<User> get activeWorkers =>
      _items.where((w) => w.status == AccountStatus.active && w.isActive).toList();

  @override
  List<User> get inactiveWorkers =>
      _items.where((w) => w.status == AccountStatus.inactive).toList();

  @override
  bool get isLoading => false;

  @override
  Future<void> loadWorkers() async {}

  void setWorkers(List<User> next) {
    _items = next;
    notifyListeners();
  }
}

class _LiveVehicleProvider extends VehicleProvider {
  List<Vehicle> _items;
  _LiveVehicleProvider(this._items);

  @override
  List<Vehicle> get vehicles => _items;

  @override
  int get availableCount =>
      _items.where((v) => v.status == VehicleStatus.available).length;

  @override
  int get inUseCount =>
      _items.where((v) => v.status == VehicleStatus.inUse).length;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadVehicles() async {}

  void setVehicles(List<Vehicle> next) {
    _items = next;
    notifyListeners();
  }
}

class _LiveZoneProvider extends ZoneProvider {
  List<Zone> _items;
  _LiveZoneProvider(this._items);

  @override
  List<Zone> get zones => _items;

  @override
  int get activeCount => _items.where((z) => z.isActive).length;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadZones() async {}

  void setZones(List<Zone> next) {
    _items = next;
    notifyListeners();
  }
}

class _LiveTaskProvider extends TaskProvider {
  List<Task> _items;
  final List<User> _assignable;
  final List<Task> createdTasks = [];

  _LiveTaskProvider(this._items, {List<User> assignable = const []})
      : _assignable = assignable;

  @override
  List<Task> get allTasks => _items;

  @override
  List<Task> get tasks => _items;

  @override
  List<User> get assignableWorkers => _assignable;

  @override
  int get pendingCount =>
      _items.where((t) => t.status == TaskStatus.pending).length;

  @override
  int get inProgressCount =>
      _items.where((t) => t.status == TaskStatus.inProgress).length;

  @override
  int get completedCount =>
      _items.where((t) => t.status == TaskStatus.completed).length;

  @override
  int get overdueCount => _items.where((t) => t.isOverdue).length;

  @override
  int completedTodayCountAt([DateTime? now]) {
    final ref = (now ?? DateTime.now()).toLocal();
    return _items.where((t) {
      if (t.status != TaskStatus.completed) return false;
      final completed = t.completedDate;
      if (completed == null) return false;
      final localCompleted = completed.toLocal();
      return localCompleted.year == ref.year &&
          localCompleted.month == ref.month &&
          localCompleted.day == ref.day;
    }).length;
  }

  @override
  bool get isLoading => false;

  @override
  void startPolling({int intervalSeconds = 5}) {}

  @override
  void stopPolling() {}

  @override
  Future<void> loadTasks() async {}

  @override
  Future<void> createTask(
    Task task, {
    String? actorId,
    String? actorName,
  }) async {
    createdTasks.add(task);
  }

  void setTasks(List<Task> next) {
    _items = next;
    notifyListeners();
  }
}

class _StubWorkerProvider extends WorkerProvider {
  // Deliberately non-empty local counts to verify AdminDashboard uses AdminWorkersProvider.
  @override
  int get availableCount => 99;

  @override
  int get busyCount => 1;

  @override
  Future<void> loadWorkers() async {}
}

class _StubInboundProvider extends InboundProvider {
  @override
  Future<void> loadOrders() async {}
}

class _StubOutboundProvider extends OutboundProvider {
  @override
  Future<void> loadOrders() async {}
}

class _StubActivityLogProvider extends ActivityLogProvider {
  @override
  Future<void> loadLogs() async {}
}

class _StubPresenceProvider extends PresenceProvider {
  @override
  Future<void> loadPresence() async {}
}

class _StubNotificationProvider extends NotificationProvider {
  @override
  Future<void> loadNotifications(String userId) async {}
}

class _StubChatProvider extends ChatProvider {
  @override
  int get totalUnreadCount => 0;
}

void main() {
  final todayNoon = () {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, 12, 0);
  }();
  final yesterdayNoon = todayNoon.subtract(const Duration(days: 1));
  final tomorrowNoon = todayNoon.add(const Duration(days: 1));

  final adminUser = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Alice Admin',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: yesterdayNoon,
  );

  User makeWorker(String id, {bool isActive = true, AccountStatus status = AccountStatus.active}) =>
      User(
        id: id,
        email: '$id@waresphere.test',
        name: 'Worker $id',
        role: UserRole.worker,
        status: status,
        isActive: isActive,
        createdAt: yesterdayNoon,
      );

  Product makeProduct(String id, {required int qty, required int min}) => Product(
        id: id,
        name: 'Product $id',
        sku: 'SKU-$id',
        batchNumber: 'B1',
        quantity: qty,
        minStockLevel: min,
        unitPrice: 10,
        category: 'General',
        zoneId: 'z1',
        supplierId: 'sup1',
        createdAt: yesterdayNoon,
      );

  Vehicle makeVehicle(String id, VehicleStatus status) => Vehicle(
        id: id,
        name: 'Vehicle $id',
        registrationNumber: 'REG-$id',
        type: VehicleType.forklift,
        status: status,
        capacity: 10,
        lastMaintenance: yesterdayNoon,
        nextMaintenanceDue: tomorrowNoon,
        createdAt: yesterdayNoon,
      );

  Zone makeZone(String id, {bool isActive = true}) => Zone(
        id: id,
        name: 'Zone $id',
        code: 'Z-$id',
        type: ZoneType.storage,
        capacity: 10,
        isActive: isActive,
        createdAt: yesterdayNoon,
      );

  Task makeTask(
    String id, {
    required TaskStatus status,
    required DateTime dueDate,
    DateTime? completedDate,
  }) =>
      Task(
        id: id,
        title: 'Task $id',
        description: 'Desc',
        type: TaskType.pick,
        priority: TaskPriority.medium,
        status: status,
        assignedWorkerId: 'w1',
        assignedWorkerIds: const ['w1'],
        dueDate: dueDate,
        completedDate: completedDate,
        createdAt: yesterdayNoon,
      );

  StatCard cardByTitle(WidgetTester tester, String title) {
    final finder = find.ancestor(
      of: find.text(title),
      matching: find.byType(StatCard),
    );
    expect(finder, findsOneWidget);
    return tester.widget<StatCard>(finder);
  }

  test('formatDateTime uses plain "dd MMM yyyy, h:mm a" format', () {
    expect(
      formatDateTime(DateTime(2026, 12, 9, 14, 30)),
      '09 Dec 2026, 2:30 PM',
    );
    expect(
      formatDateTime(DateTime(2026, 1, 5, 9, 5)),
      '05 Jan 2026, 9:05 AM',
    );
  });

  test('TaskProvider.completedTodayCountAt filters by local calendar date', () {
    final nowLocal = DateTime(2026, 12, 9, 19, 30);
    final yesterdayTask = makeTask(
      't_yest',
      status: TaskStatus.completed,
      dueDate: nowLocal,
      completedDate: DateTime(2026, 12, 8, 23, 55),
    );
    final todayTask = makeTask(
      't_today',
      status: TaskStatus.completed,
      dueDate: nowLocal,
      completedDate: DateTime(2026, 12, 9, 0, 5),
    );
    final nullTsCompleted = makeTask(
      't_null',
      status: TaskStatus.completed,
      dueDate: nowLocal,
      completedDate: null,
    );

    final prov = _LiveTaskProvider([yesterdayTask, todayTask, nullTsCompleted]);
    expect(prov.completedCount, 3);
    expect(prov.completedTodayCountAt(nowLocal), 1);
  });

  testWidgets(
    'AdminDashboard shows live Firestore-backed counts and updates automatically on provider changes without pull-to-refresh',
    (tester) async {
      final invProv = _LiveInventoryProvider([
        makeProduct('p1', qty: 10, min: 5),
        makeProduct('p2', qty: 2, min: 5),
      ]);
      final workersProv = _LiveAdminWorkersProvider([
        makeWorker('w1', isActive: true, status: AccountStatus.active),
        makeWorker('w2', isActive: false, status: AccountStatus.pending),
        makeWorker('w3', isActive: false, status: AccountStatus.inactive),
      ]);
      final vehProv = _LiveVehicleProvider([
        makeVehicle('v1', VehicleStatus.available),
        makeVehicle('v2', VehicleStatus.inUse),
        makeVehicle('v3', VehicleStatus.maintenance),
      ]);
      final zoneProv = _LiveZoneProvider([
        makeZone('z1', isActive: true),
        makeZone('z2', isActive: false),
      ]);
      final taskProv = _LiveTaskProvider([
        makeTask('t1', status: TaskStatus.pending, dueDate: yesterdayNoon), // overdue
        makeTask('t2', status: TaskStatus.pending, dueDate: tomorrowNoon),
        makeTask('t3', status: TaskStatus.inProgress, dueDate: tomorrowNoon),
        makeTask(
          't4',
          status: TaskStatus.completed,
          dueDate: todayNoon,
          completedDate: todayNoon,
        ),
        makeTask(
          't5',
          status: TaskStatus.completed,
          dueDate: yesterdayNoon,
          completedDate: yesterdayNoon,
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(adminUser)),
            ChangeNotifierProvider<InventoryProvider>.value(value: invProv),
            ChangeNotifierProvider<AdminWorkersProvider>.value(value: workersProv),
            ChangeNotifierProvider<WorkerProvider>(create: (_) => _StubWorkerProvider()),
            ChangeNotifierProvider<VehicleProvider>.value(value: vehProv),
            ChangeNotifierProvider<ZoneProvider>.value(value: zoneProv),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
            ChangeNotifierProvider<InboundProvider>(create: (_) => _StubInboundProvider()),
            ChangeNotifierProvider<OutboundProvider>(create: (_) => _StubOutboundProvider()),
            ChangeNotifierProvider<ActivityLogProvider>(create: (_) => _StubActivityLogProvider()),
            ChangeNotifierProvider<PresenceProvider>(create: (_) => _StubPresenceProvider()),
            ChangeNotifierProvider<NotificationProvider>(create: (_) => _StubNotificationProvider()),
            ChangeNotifierProvider<ChatProvider>(create: (_) => _StubChatProvider()),
          ],
          child: const MaterialApp(home: AdminDashboard()),
        ),
      );
      await tester.pump();

      // Verify initial live snapshot counts (and not local WorkerProvider's 99)
      var c = cardByTitle(tester, 'Products');
      expect(c.value, '2');
      expect(c.subtitle, '1 low stock');

      c = cardByTitle(tester, 'Workers');
      expect(c.value, '1');
      expect(c.subtitle, '3 total');

      c = cardByTitle(tester, 'Vehicles');
      expect(c.value, '3');
      expect(c.subtitle, '1 in use');

      c = cardByTitle(tester, 'Pending Tasks');
      expect(c.value, '2');
      expect(c.subtitle, '1 overdue');

      c = cardByTitle(tester, 'Zones');
      expect(c.value, '2');
      expect(c.subtitle, '1 active');

      c = cardByTitle(tester, 'In Progress');
      expect(c.value, '1');
      expect(c.subtitle, '1 done today');

      // Update providers while dashboard stays open (no pull-to-refresh)
      invProv.setProducts([
        makeProduct('p1', qty: 1, min: 5),
        makeProduct('p2', qty: 2, min: 5),
        makeProduct('p3', qty: 20, min: 5),
      ]);
      workersProv.setWorkers([
        makeWorker('w1', isActive: true, status: AccountStatus.active),
        makeWorker('w2', isActive: true, status: AccountStatus.active),
        makeWorker('w3', isActive: false, status: AccountStatus.inactive),
        makeWorker('w4', isActive: false, status: AccountStatus.pending),
      ]);
      vehProv.setVehicles([
        makeVehicle('v1', VehicleStatus.inUse),
        makeVehicle('v2', VehicleStatus.inUse),
        makeVehicle('v3', VehicleStatus.available),
        makeVehicle('v4', VehicleStatus.available),
      ]);
      zoneProv.setZones([
        makeZone('z1', isActive: true),
        makeZone('z2', isActive: true),
        makeZone('z3', isActive: true),
      ]);
      taskProv.setTasks([
        makeTask('t1', status: TaskStatus.pending, dueDate: yesterdayNoon),
        makeTask(
          't2',
          status: TaskStatus.completed,
          dueDate: todayNoon,
          completedDate: todayNoon,
        ),
        makeTask('t3', status: TaskStatus.inProgress, dueDate: tomorrowNoon),
        makeTask('t6', status: TaskStatus.inProgress, dueDate: tomorrowNoon),
        makeTask(
          't4',
          status: TaskStatus.completed,
          dueDate: todayNoon,
          completedDate: todayNoon,
        ),
        makeTask(
          't5',
          status: TaskStatus.completed,
          dueDate: yesterdayNoon,
          completedDate: yesterdayNoon,
        ),
      ]);
      await tester.pump();

      c = cardByTitle(tester, 'Products');
      expect(c.value, '3');
      expect(c.subtitle, '2 low stock');

      c = cardByTitle(tester, 'Workers');
      expect(c.value, '2');
      expect(c.subtitle, '4 total');

      c = cardByTitle(tester, 'Vehicles');
      expect(c.value, '4');
      expect(c.subtitle, '2 in use');

      c = cardByTitle(tester, 'Pending Tasks');
      expect(c.value, '1');
      expect(c.subtitle, '1 overdue');

      c = cardByTitle(tester, 'Zones');
      expect(c.value, '3');
      expect(c.subtitle, '3 active');

      c = cardByTitle(tester, 'In Progress');
      expect(c.value, '2');
      expect(c.subtitle, '2 done today');
    },
  );

  testWidgets(
    'Create Task displays formatted due-date before and after picking date & time and preserves selected deadline',
    (tester) async {
      final w1 = makeWorker('w1');
      final taskProv = _LiveTaskProvider([], assignable: [w1]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(adminUser)),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
            ChangeNotifierProvider<WorkerProvider>(create: (_) => _StubWorkerProvider()),
          ],
          child: const MaterialApp(home: TasksScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('New Task'));
      await tester.pumpAndSettle();

      // Verify initial due-date label uses plain comma format with no corrupted separator
      final dueBeforeFinder = find.textContaining('Due: ');
      expect(dueBeforeFinder, findsOneWidget);
      final dueBeforeText = tester.widget<Text>(dueBeforeFinder).data!;
      expect(dueBeforeText, contains(', '));
      expect(dueBeforeText.contains('â'), isFalse);

      // Tap Change to select date and time
      final now = DateTime.now();
      final nextMonthDay = DateTime(now.year, now.month, now.day).add(const Duration(days: 5));

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();

      // Pick the 5-days-ahead day if visible in current month calendar, else advance month
      if (find.text('${nextMonthDay.day}').evaluate().isEmpty) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('${nextMonthDay.day}').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Switch TimePicker to text-input mode and enter 2:30 PM deterministically
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final timeFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(timeFields.at(0), '2');
      await tester.enterText(timeFields.at(1), '30');
      if (find.text('PM').evaluate().isNotEmpty) {
        await tester.tap(find.text('PM'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final expectedDue = DateTime(
        nextMonthDay.year,
        nextMonthDay.month,
        nextMonthDay.day,
        14,
        30,
      );
      final expectedLabel = 'Due: ${formatDateTime(expectedDue)}';
      expect(find.text(expectedLabel), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Task Title *'),
        'Deadline Verification Task',
      );
      final submitBtn = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(taskProv.createdTasks.length, 1);
      expect(taskProv.createdTasks.single.dueDate, expectedDue);
    },
  );
}
