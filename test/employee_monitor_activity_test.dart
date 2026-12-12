import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/screens/activity_log_screen.dart';
import 'package:waresphere/screens/employee_monitor_screen.dart';
import 'package:waresphere/screens/tasks_screen.dart';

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAdminWorkersProvider extends AdminWorkersProvider {
  final List<User> _items;
  _TestAdminWorkersProvider(this._items);

  @override
  List<User> get allWorkers => _items;

  @override
  List<User> get activeWorkers =>
      _items.where((w) => w.status == AccountStatus.active && w.isActive).toList();

  @override
  bool get isLoading => false;

  @override
  Future<void> loadWorkers() async {}
}

class _TestTaskProvider extends TaskProvider {
  final List<Task> _items;
  _TestTaskProvider(this._items);

  @override
  List<Task> get allTasks => _items;

  @override
  List<Task> get tasks => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadTasks() async {}
}

class _TestActivityLogProvider extends ActivityLogProvider {
  final List<ActivityLog> _items;
  _TestActivityLogProvider(this._items);

  @override
  List<ActivityLog> get logs => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadLogs() async {}
}

class _TestPresenceProvider extends PresenceProvider {
  @override
  bool get isLoading => false;

  @override
  Future<void> loadPresence() async {}
}

void main() {
  final now = DateTime(2026, 12, 9, 10, 0);

  final adminUser = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Admin Lead',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );

  final worker1 = User(
    id: 'uid_worker_1',
    email: 'alice@waresphere.test',
    name: 'Alice Worker',
    role: UserRole.worker,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );

  final worker2 = User(
    id: 'uid_worker_2',
    email: 'bob@waresphere.test',
    name: 'Bob Worker',
    role: UserRole.worker,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );

  final pendingWorker = User(
    id: 'uid_worker_pending',
    email: 'pending@waresphere.test',
    name: 'Pending Worker',
    role: UserRole.worker,
    status: AccountStatus.pending,
    isActive: false,
    createdAt: now,
  );

  final sampleTasks = [
    Task(
      id: 'task_a1',
      title: 'Alice Task Completed',
      description: 'Verify pallet',
      type: TaskType.unload,
      priority: TaskPriority.high,
      status: TaskStatus.completed,
      assignedWorkerId: worker1.id,
      assignedWorkerIds: [worker1.id],
      dueDate: now.add(const Duration(days: 1)),
      completedDate: now,
      createdAt: now,
      progressPercent: 100,
    ),
    Task(
      id: 'task_a2',
      title: 'Alice Task Pending',
      description: 'Restock aisle B',
      type: TaskType.pick,
      priority: TaskPriority.medium,
      status: TaskStatus.pending,
      assignedWorkerId: worker1.id,
      assignedWorkerIds: [worker1.id],
      dueDate: now.add(const Duration(days: 2)),
      createdAt: now,
      progressPercent: 0,
    ),
    Task(
      id: 'task_b1',
      title: 'Bob Exclusive Task',
      description: 'Load dock 4',
      type: TaskType.load,
      priority: TaskPriority.medium,
      status: TaskStatus.inProgress,
      assignedWorkerId: worker2.id,
      assignedWorkerIds: [worker2.id],
      dueDate: now.add(const Duration(days: 1)),
      createdAt: now,
      progressPercent: 50,
    ),
  ];

  testWidgets(
    'EmployeeMonitorScreen shows real workers and "View all tasks" filters to selected worker only',
    (tester) async {
      final workersProv = _TestAdminWorkersProvider([worker1, worker2, pendingWorker]);
      final taskProv = _TestTaskProvider(sampleTasks);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(adminUser)),
            ChangeNotifierProvider<AdminWorkersProvider>.value(value: workersProv),
            ChangeNotifierProvider<PresenceProvider>(create: (_) => _TestPresenceProvider()),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
            ChangeNotifierProvider<WorkerProvider>(create: (_) => WorkerProvider()),
          ],
          child: const MaterialApp(
            home: EmployeeMonitorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Active workers rendered; pending worker excluded
      expect(find.text('Alice Worker'), findsOneWidget);
      expect(find.text('Bob Worker'), findsOneWidget);
      expect(find.text('Pending Worker'), findsNothing);

      // Expand Alice Worker card to reveal her preview tasks & "View all" button
      await tester.tap(find.text('Alice Worker'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('View all 2 tasks →'));
      await tester.pumpAndSettle();
      expect(find.text('View all 2 tasks →'), findsOneWidget);

      // Tap "View all 2 tasks →" for Alice
      await tester.tap(find.text('View all 2 tasks →'));
      await tester.pumpAndSettle();

      expect(find.byType(TasksScreen), findsOneWidget);
      expect(find.text('Alice Worker Tasks'), findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Alice Task Completed'), findsOneWidget);
      expect(find.text('Alice Task Pending'), findsOneWidget);
      expect(find.text('Bob Exclusive Task'), findsNothing);

      // Navigate back and verify Bob's "View all" shows only Bob's tasks
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Bob Worker'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bob Worker'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('View all 1 tasks →'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View all 1 tasks →'));
      await tester.pumpAndSettle();

      expect(find.text('Bob Worker Tasks'), findsOneWidget);
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Bob Exclusive Task'), findsOneWidget);
      expect(find.text('Alice Task Completed'), findsNothing);
      expect(find.text('Alice Task Pending'), findsNothing);
    },
  );

  testWidgets(
    'ActivityLogScreen renders live task activity events with actor, action, and task ID',
    (tester) async {
      final logs = [
        ActivityLog(
          id: 'log1',
          actorUid: adminUser.id,
          actorId: adminUser.id,
          actorName: adminUser.name,
          action: 'assigned task "Alice Task Pending" to Alice Worker',
          entityType: ActivityEntityType.task,
          entityId: 'task_a2',
          taskId: 'task_a2',
          entityName: 'Alice Task Pending',
          eventType: 'task_assigned',
          timestamp: now,
        ),
        ActivityLog(
          id: 'log2',
          actorUid: adminUser.id,
          actorId: adminUser.id,
          actorName: adminUser.name,
          action: 'reassigned task "Bob Exclusive Task" to Bob Worker',
          entityType: ActivityEntityType.task,
          entityId: 'task_b1',
          taskId: 'task_b1',
          entityName: 'Bob Exclusive Task',
          eventType: 'task_reassigned',
          timestamp: now.add(const Duration(minutes: 5)),
        ),
        ActivityLog(
          id: 'log3',
          actorUid: worker1.id,
          actorId: worker1.id,
          actorName: worker1.name,
          action: 'completed task "Alice Task Completed"',
          entityType: ActivityEntityType.task,
          entityId: 'task_a1',
          taskId: 'task_a1',
          entityName: 'Alice Task Completed',
          eventType: 'task_completed',
          timestamp: now.add(const Duration(minutes: 10)),
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider<ActivityLogProvider>.value(
          value: _TestActivityLogProvider(logs),
          child: const MaterialApp(
            home: ActivityLogScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Admin Lead •'), findsNWidgets(2));
      expect(find.textContaining('Alice Worker •'), findsOneWidget);
      expect(find.textContaining('assigned task "Alice Task Pending"'), findsOneWidget);
      expect(find.textContaining('reassigned task "Bob Exclusive Task"'), findsOneWidget);
      expect(find.textContaining('completed task "Alice Task Completed"'), findsOneWidget);
      expect(find.textContaining('Task task_a1'), findsOneWidget);
    },
  );

  test('ActivityLog.taskEventData and fromFirestore preserve UID, taskId, action, and timestamps', () {
    final payload = ActivityLog.taskEventData(
      logId: 'evt_1',
      actorUid: 'uid_worker_1',
      actorName: 'Alice Worker',
      taskId: 'task_99',
      taskTitle: 'Cycle Count',
      eventType: 'task_completed',
      action: 'completed task "Cycle Count"',
      metadata: const {'previousStatus': 'inProgress'},
    );

    expect(payload['id'], 'evt_1');
    expect(payload['actorUid'], 'uid_worker_1');
    expect(payload['actorId'], 'uid_worker_1');
    expect(payload['taskId'], 'task_99');
    expect(payload['entityId'], 'task_99');
    expect(payload['entityType'], 'task');
    expect(payload['eventType'], 'task_completed');
    expect(payload['timestamp'], isA<FieldValue>());
    expect(payload['createdAt'], isA<FieldValue>());

    final parsed = ActivityLog.fromFirestore('evt_1', {
      'id': 'evt_1',
      'actorUid': 'uid_worker_1',
      'actorName': 'Alice Worker',
      'taskId': 'task_99',
      'entityName': 'Cycle Count',
      'entityType': 'task',
      'eventType': 'task_completed',
      'action': 'completed task "Cycle Count"',
      'timestamp': Timestamp.fromDate(now),
    });

    expect(parsed.actorUid, 'uid_worker_1');
    expect(parsed.taskId, 'task_99');
    expect(parsed.eventType, 'task_completed');
    expect(parsed.entityType, ActivityEntityType.task);
    expect(parsed.timestamp, now);
  });

  testWidgets(
    'ActivityLogScreen filter transitions All -> Task -> All with both task and non-task entries',
    (tester) async {
      final logs = [
        ActivityLog(
          id: 'log_task_1',
          actorUid: adminUser.id,
          actorId: adminUser.id,
          actorName: adminUser.name,
          action: 'assigned task "Pick Aisle 3"',
          entityType: ActivityEntityType.task,
          entityId: 'task_3',
          taskId: 'task_3',
          entityName: 'Pick Aisle 3',
          eventType: 'task_assigned',
          timestamp: now,
        ),
        ActivityLog(
          id: 'log_inv_1',
          actorUid: adminUser.id,
          actorId: adminUser.id,
          actorName: adminUser.name,
          action: 'updated stock for "Steel Bolts"',
          entityType: ActivityEntityType.inventory,
          entityId: 'prod_1',
          entityName: 'Steel Bolts',
          timestamp: now.add(const Duration(minutes: 2)),
        ),
        ActivityLog(
          id: 'log_veh_1',
          actorUid: adminUser.id,
          actorId: adminUser.id,
          actorName: adminUser.name,
          action: 'recorded arrival of "Dock Truck 2"',
          entityType: ActivityEntityType.vehicle,
          entityId: 'veh_2',
          entityName: 'Dock Truck 2',
          timestamp: now.add(const Duration(minutes: 4)),
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider<ActivityLogProvider>.value(
          value: _TestActivityLogProvider(logs),
          child: const MaterialApp(
            home: ActivityLogScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. All initially shows both task and non-task entries
      expect(find.text('assigned task "Pick Aisle 3"'), findsOneWidget);
      expect(find.text('updated stock for "Steel Bolts"'), findsOneWidget);
      expect(find.text('recorded arrival of "Dock Truck 2"'), findsOneWidget);

      // 2. Select Task -> shows only task entry
      await tester.tap(find.byIcon(Icons.filter_list_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Task').last);
      await tester.pumpAndSettle();

      expect(find.text('assigned task "Pick Aisle 3"'), findsOneWidget);
      expect(find.text('updated stock for "Steel Bolts"'), findsNothing);
      expect(find.text('recorded arrival of "Dock Truck 2"'), findsNothing);

      // 3. Select All -> clears filter and restores non-task entries alongside task entry
      await tester.tap(find.byIcon(Icons.filter_list_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();

      expect(find.text('assigned task "Pick Aisle 3"'), findsOneWidget);
      expect(find.text('updated stock for "Steel Bolts"'), findsOneWidget);
      expect(find.text('recorded arrival of "Dock Truck 2"'), findsOneWidget);
    },
  );

  test('ActivityLogProvider.bindAuth ignores non-admin users and clears cleanly on sign-out', () {
    final provider = ActivityLogProvider();
    provider.bindAuth(worker1);
    expect(provider.hasActiveListener, isFalse);
    expect(provider.logs, isEmpty);

    provider.bindAuth(null);
    expect(provider.hasActiveListener, isFalse);
    expect(provider.logs, isEmpty);
    provider.dispose();
  });
}
