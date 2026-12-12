import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/screens/inventory_screen.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/worker_item_locator_screen.dart';
import 'package:waresphere/services/push_notification_service.dart';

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

class _StubTaskProvider extends TaskProvider {
  final List<Task> _items;
  _StubTaskProvider(this._items);
  @override
  List<Task> get allTasks => _items;
  @override
  Future<void> loadTasks() async {}
  @override
  Stream<List<TaskComment>> watchComments(String taskId) => Stream.value(const []);
}

class _StubInventoryProvider extends InventoryProvider {
  @override
  List<Product> get allProducts => const [];
  @override
  List<Product> get products => const [];
  @override
  Future<void> loadProducts() async {}
}

class _StubZoneProvider extends ZoneProvider {
  @override
  List<Zone> get zones => const [];
  @override
  Future<void> loadZones() async {}
}

class _StubWorkerProvider extends WorkerProvider {
  @override
  Future<void> loadWorkers() async {}
}

class _StubChatProvider extends ChatProvider {
  @override
  List<ChatMessage> messagesForConversation(String conversationId) => const [];
}

void main() {
  final now = DateTime(2026, 12, 11, 10, 0);
  final activeWorker = User(
    id: 'w1',
    email: 'w1@waresphere.test',
    name: 'Bob Worker',
    role: UserRole.worker,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );
  final activeAdmin = User(
    id: 'a1',
    email: 'a1@waresphere.test',
    name: 'Alice Admin',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );
  final inactiveWorker = activeWorker.copyWith(isActive: false, status: AccountStatus.inactive);

  test('PushNotificationService parses notification payloads and generates deterministic token doc IDs', () {
    expect(
      PushNotificationService.parsePayload({'screen': 'task', 'taskId': 't1'}),
      const PushRouteTarget(destination: PushDestination.task, entityId: 't1'),
    );
    expect(
      PushNotificationService.parsePayload({
        'screen': 'chat',
        'conversationId': 'a1_w1',
        'partnerId': 'a1',
        'partnerName': 'Alice Admin',
      }),
      const PushRouteTarget(
        destination: PushDestination.chat,
        entityId: 'a1_w1',
        secondaryId: 'a1',
        label: 'Alice Admin',
      ),
    );
    expect(
      PushNotificationService.parsePayload({'screen': 'inventory'}),
      const PushRouteTarget(destination: PushDestination.inventory),
    );
    expect(
      PushNotificationService.parsePayload({'screen': 'workers'}),
      const PushRouteTarget(destination: PushDestination.workers),
    );
    expect(
      PushNotificationService.parsePayload({'screen': 'dashboard'}),
      const PushRouteTarget(destination: PushDestination.dashboard),
    );
    expect(PushNotificationService.parsePayload({'screen': 'task'}), isNull);
    expect(PushNotificationService.parsePayload({'screen': 'unknown'}), isNull);

    final idA = PushNotificationService.tokenDocId('device_token_abc_1234567890');
    final idA2 = PushNotificationService.tokenDocId('device_token_abc_1234567890');
    final idB = PushNotificationService.tokenDocId('device_token_xyz_1234567890');
    expect(idA, idA2);
    expect(idA, isNot(idB));
  });

  test('PushNotificationService enforces role and active status for targets', () {
    const workersTarget = PushRouteTarget(destination: PushDestination.workers);
    const taskTarget = PushRouteTarget(destination: PushDestination.task, entityId: 't1');

    expect(PushNotificationService.canAccessTarget(activeAdmin, workersTarget), isTrue);
    expect(PushNotificationService.canAccessTarget(activeWorker, workersTarget), isFalse);
    expect(PushNotificationService.canAccessTarget(inactiveWorker, taskTarget), isFalse);
  });

  testWidgets('Notification tap routes to TaskDetailScreen, ChatScreen, and role-appropriate Inventory screen', (tester) async {
    final navKey = GlobalKey<NavigatorState>();
    final task = Task(
      id: 't1',
      title: 'Unload Dock 1',
      description: 'Check pallet seals',
      type: TaskType.unload,
      priority: TaskPriority.high,
      status: TaskStatus.pending,
      assignedWorkerId: 'w1',
      assignedWorkerIds: const ['w1'],
      dueDate: now.add(const Duration(hours: 2)),
      createdAt: now,
    );

    Widget buildHarness(User user) => MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(user)),
            ChangeNotifierProvider<TaskProvider>(create: (_) => _StubTaskProvider([task])),
            ChangeNotifierProvider<InventoryProvider>(create: (_) => _StubInventoryProvider()),
            ChangeNotifierProvider<ZoneProvider>(create: (_) => _StubZoneProvider()),
            ChangeNotifierProvider<WorkerProvider>(create: (_) => _StubWorkerProvider()),
            ChangeNotifierProvider<ChatProvider>(create: (_) => _StubChatProvider()),
          ],
          child: MaterialApp(
            navigatorKey: navKey,
            home: const Scaffold(body: Text('Root Dashboard')),
          ),
        );

    await tester.pumpWidget(buildHarness(activeWorker));
    await tester.pump();

    // Worker tap -> TaskDetailScreen
    PushNotificationService.navigateToTarget(
      navigator: navKey.currentState!,
      currentUser: activeWorker,
      target: const PushRouteTarget(destination: PushDestination.task, entityId: 't1'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailScreen), findsOneWidget);

    // Worker tap -> ChatScreen
    PushNotificationService.navigateToTarget(
      navigator: navKey.currentState!,
      currentUser: activeWorker,
      target: const PushRouteTarget(
        destination: PushDestination.chat,
        entityId: 'a1_w1',
        secondaryId: 'a1',
        label: 'Alice Admin',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);

    // Worker tap -> WorkerItemLocatorScreen
    PushNotificationService.navigateToTarget(
      navigator: navKey.currentState!,
      currentUser: activeWorker,
      target: const PushRouteTarget(destination: PushDestination.inventory),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WorkerItemLocatorScreen), findsOneWidget);

    // Admin tap -> InventoryScreen
    await tester.pumpWidget(buildHarness(activeAdmin));
    await tester.pump();
    PushNotificationService.navigateToTarget(
      navigator: navKey.currentState!,
      currentUser: activeAdmin,
      target: const PushRouteTarget(destination: PushDestination.inventory),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InventoryScreen), findsOneWidget);
  });
}
