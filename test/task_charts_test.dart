import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/analytics_screen.dart';
import 'package:waresphere/screens/worker_dashboard.dart';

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
  bool get hasLinkedPhone => _user.phone?.isNotEmpty == true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestTaskProvider extends TaskProvider {
  List<Task> _items = [];
  bool _loading = false;
  String? _err;

  @override
  List<Task> get allTasks => _items;

  @override
  List<Task> get tasks => _items;

  @override
  bool get isLoading => _loading;

  @override
  String? get error => _err;

  @override
  Future<void> loadTasks() async {}

  @override
  Future<void> updateTaskStatus(
    String taskId,
    TaskStatus newStatus, {
    String? actorId,
    String? actorName,
  }) async {
    _items = _items
        .map((t) => t.id == taskId
            ? t.copyWith(
                status: newStatus,
                progressPercent: newStatus == TaskStatus.completed ? 100 : t.progressPercent,
              )
            : t)
        .toList();
    notifyListeners();
  }

  void setState({List<Task>? items, bool? isLoading, String? error}) {
    if (items != null) _items = items;
    if (isLoading != null) _loading = isLoading;
    _err = error;
    notifyListeners();
  }
}

class _StubNotificationProvider extends NotificationProvider {
  @override
  List<AppNotification> get notifications => const [];

  @override
  int get unreadCount => 0;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadNotifications(String userId) async {}
}

class _StubZoneProvider extends ZoneProvider {
  @override
  List<Zone> get zones => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadZones() async {}
}

class _StubInventoryProvider extends InventoryProvider {
  @override
  List<Product> get allProducts => const [];

  @override
  List<Product> get products => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadProducts() async {}
}

class _StubWorkerProvider extends WorkerProvider {
  @override
  List<Worker> get workers => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadWorkers() async {}
}

class _StubChatProvider extends ChatProvider {
  @override
  int get totalUnreadCount => 0;

  @override
  bool get isLoading => false;

  @override
  User? resolveAdminPartner() => null;
}

Task _makeTask({
  required String id,
  required String workerId,
  required TaskStatus status,
}) {
  final now = DateTime(2026, 12, 9);
  return Task(
    id: id,
    title: 'Task $id',
    description: 'Desc $id',
    type: TaskType.pick,
    priority: TaskPriority.medium,
    status: status,
    assignedWorkerId: workerId,
    assignedWorkerIds: [workerId],
    dueDate: now.add(const Duration(days: 1)),
    createdAt: now,
  );
}

void main() {
  testWidgets('Worker progress chart handles loading, error, zero tasks, worker-only filter, and completion updates', (tester) async {
    final worker1 = User(
      id: 'w1',
      email: 'w1@waresphere.test',
      name: 'Bob Worker',
      role: UserRole.worker,
      isActive: true,
      createdAt: DateTime(2026, 12, 9),
    );
    final taskProv = _TestTaskProvider()..setState(isLoading: true, items: const []);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(worker1)),
          ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
          ChangeNotifierProvider<NotificationProvider>.value(value: _StubNotificationProvider()),
          ChangeNotifierProvider<ZoneProvider>.value(value: _StubZoneProvider()),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider()),
          ChangeNotifierProvider<ChatProvider>.value(value: _StubChatProvider()),
        ],
        child: const MaterialApp(home: WorkerDashboard()),
      ),
    );
    await tester.pump();

    // 1. Loading state — no empty PieChart
    expect(find.text('Loading task progress...'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 2. Error state — no empty PieChart
    taskProv.setState(isLoading: false, error: 'Failed to stream tasks.', items: const []);
    await tester.pump();
    expect(find.text('Failed to stream tasks.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 3. Zero assigned tasks for w1 (even while w2 has tasks) — no empty PieChart
    taskProv.setState(
      isLoading: false,
      error: null,
      items: [_makeTask(id: 'other', workerId: 'w2', status: TaskStatus.completed)],
    );
    await tester.pump();
    expect(find.text('No assigned tasks yet'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 4. Assigned tasks for w1 (plus w2 tasks ignored)
    taskProv.setState(
      items: [
        _makeTask(id: 't1', workerId: 'w1', status: TaskStatus.pending),
        _makeTask(id: 't2', workerId: 'w1', status: TaskStatus.inProgress),
        _makeTask(id: 'other', workerId: 'w2', status: TaskStatus.completed),
      ],
    );
    await tester.pump();
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();
    expect(find.byType(PieChart), findsOneWidget);
    expect(find.text('Completed (0)'), findsOneWidget);
    expect(find.text('In Progress (1)'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);

    // 5. Completing t2 updates chart counts live
    await taskProv.updateTaskStatus('t2', TaskStatus.completed);
    await tester.pump();
    expect(find.text('Completed (1)'), findsOneWidget);
    expect(find.text('In Progress (0)'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Admin task-status chart handles loading, error, zero tasks, summarizes all tasks, and updates on completion', (tester) async {
    final taskProv = _TestTaskProvider()..setState(isLoading: true, items: const []);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
          ChangeNotifierProvider<InventoryProvider>.value(value: _StubInventoryProvider()),
          ChangeNotifierProvider<WorkerProvider>.value(value: _StubWorkerProvider()),
        ],
        child: const MaterialApp(home: AnalyticsScreen()),
      ),
    );
    await tester.pump();

    // 1. Loading state — no empty PieChart
    expect(find.text('Loading task metrics...'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 2. Error state — no empty PieChart
    taskProv.setState(isLoading: false, error: 'Failed to stream tasks.', items: const []);
    await tester.pump();
    expect(find.text('Failed to stream tasks.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 3. Zero tasks state — no empty PieChart
    taskProv.setState(isLoading: false, error: null, items: const []);
    await tester.pump();
    expect(find.text('No tasks yet'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);

    // 4. Summarizes all tasks across workers
    taskProv.setState(
      items: [
        _makeTask(id: 't1', workerId: 'w1', status: TaskStatus.pending),
        _makeTask(id: 't2', workerId: 'w1', status: TaskStatus.inProgress),
        _makeTask(id: 't3', workerId: 'w2', status: TaskStatus.completed),
        _makeTask(id: 't4', workerId: 'w3', status: TaskStatus.cancelled),
      ],
    );
    await tester.pump();
    expect(find.byType(PieChart), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('In Progress (1)'), findsOneWidget);
    expect(find.text('Completed (1)'), findsOneWidget);
    expect(find.text('Cancelled (1)'), findsOneWidget);

    // 5. Completing t2 updates displayed counts live
    await taskProv.updateTaskStatus('t2', TaskStatus.completed);
    await tester.pump();
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('In Progress (0)'), findsOneWidget);
    expect(find.text('Completed (2)'), findsOneWidget);
    expect(find.text('Cancelled (1)'), findsOneWidget);
  });
}
