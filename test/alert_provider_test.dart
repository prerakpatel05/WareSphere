import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/screens/notifications_screen.dart';
import 'package:waresphere/widgets/notification_badge.dart';

User _user(String id, UserRole role) => User(
      id: id,
      email: '$id@waresphere.test',
      name: id,
      role: role,
      isActive: true,
      createdAt: DateTime(2026, 12, 9),
    );

AppNotification _alert(String id, String userId, {bool isRead = false, String taskId = 't1'}) =>
    AppNotification(
      id: id,
      title: 'New Task Assigned',
      body: 'Task $taskId',
      type: NotificationType.taskAssigned,
      isRead: isRead,
      createdAt: DateTime(2026, 12, 9, 12, 0),
      targetUserId: userId,
      taskId: taskId,
      relatedEntityId: taskId,
      relatedEntityType: 'task',
    );

void main() {
  test('TaskProvider.newlyAssignedWorkerIds notifies only newly assigned workers', () {
    final baseTask = Task(
      id: 't1',
      title: 'Pick Zone A',
      description: 'Pick pallets',
      type: TaskType.pick,
      priority: TaskPriority.high,
      assignedWorkerId: 'w1',
      assignedWorkerIds: const ['w1'],
      dueDate: DateTime(2026, 12, 10),
      createdAt: DateTime(2026, 12, 9),
    );

    // Reassign w1 -> w2: only w2 notified
    expect(
      TaskProvider.newlyAssignedWorkerIds(
        previousIds: const ['w1'],
        updated: baseTask.copyWith(assignedWorkerId: 'w2', assignedWorkerIds: const ['w2']),
      ),
      {'w2'},
    );

    // Add w2 alongside existing w1: only w2 notified
    expect(
      TaskProvider.newlyAssignedWorkerIds(
        previousIds: const ['w1'],
        updated: baseTask.copyWith(assignedWorkerId: 'w1', assignedWorkerIds: const ['w1', 'w2']),
      ),
      {'w2'},
    );

    // Edit title without changing assignee: nobody notified
    expect(
      TaskProvider.newlyAssignedWorkerIds(
        previousIds: const ['w1'],
        updated: baseTask.copyWith(title: 'Pick Zone A Urgent'),
      ),
      isEmpty,
    );
  });

  test('NotificationProvider streams unread count and clears listener on sign-out and account switch', () async {
    final prov = NotificationProvider();
    final ctrl1 = StreamController<List<AppNotification>>.broadcast();
    prov.watchAlertsOverride = ctrl1.stream;

    final w1 = _user('w1', UserRole.worker);
    final w2 = _user('w2', UserRole.worker);

    prov.bindAuth(w1);
    await Future<void>.delayed(Duration.zero);
    expect(ctrl1.hasListener, isTrue);

    ctrl1.add([
      _alert('a1', 'w1', isRead: false, taskId: 't1'),
      _alert('a2', 'w1', isRead: true, taskId: 't2'),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(prov.notifications.length, 2);
    expect(prov.unreadCount, 1);

    // Account switch clears previous subscription and state
    final ctrl2 = StreamController<List<AppNotification>>.broadcast();
    prov.watchAlertsOverride = ctrl2.stream;
    prov.bindAuth(w2);
    await Future<void>.delayed(Duration.zero);

    expect(ctrl1.hasListener, isFalse);
    expect(ctrl2.hasListener, isTrue);
    expect(prov.notifications, isEmpty);
    expect(prov.unreadCount, 0);

    // Sign-out cancels active listener and clears notifications
    prov.bindAuth(null);
    await Future<void>.delayed(Duration.zero);
    expect(ctrl2.hasListener, isFalse);
    expect(prov.notifications, isEmpty);
    expect(prov.unreadCount, 0);

    prov.dispose();
    await ctrl1.close();
    await ctrl2.close();
  });

  testWidgets('NotificationBadge and NotificationsScreen display live unread count and alerts', (tester) async {
    final prov = NotificationProvider();
    final ctrl = StreamController<List<AppNotification>>.broadcast();
    prov.watchAlertsOverride = ctrl.stream;
    prov.bindAuth(_user('w1', UserRole.worker));

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationProvider>.value(
        value: prov,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) {
              final np = ctx.watch<NotificationProvider>();
              return Scaffold(
                appBar: AppBar(
                  actions: [
                    NotificationBadge(
                      count: np.unreadCount,
                      onTap: () => Navigator.push(
                        ctx,
                        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    ctrl.add([
      _alert('a1', 'w1', isRead: false, taskId: 't1'),
      _alert('a2', 'w1', isRead: false, taskId: 't2'),
    ]);
    await tester.pump();
    await tester.pump();

    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(find.text('Mark all read'), findsOneWidget);
    expect(find.text('Task t1'), findsOneWidget);
    expect(find.text('Task t2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    prov.dispose();
    ctrl.close();
  });
}
