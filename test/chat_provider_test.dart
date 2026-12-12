import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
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
import 'package:waresphere/screens/admin_chat_list_screen.dart';
import 'package:waresphere/screens/admin_dashboard.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/services/chat_service.dart';

class _FakeChatService implements ChatService {
  final Map<String, StreamController<List<User>>> partnerControllers = {};
  final Map<String, StreamController<List<ChatConversation>>> convControllers = {};
  final Map<String, StreamController<List<ChatMessage>>> messageControllers = {};
  final List<(String convId, String recipientId)> markReadCalls = [];
  final List<(String senderId, String recipientId, String msg)> sentCalls = [];

  @override
  Stream<List<User>> watchActiveUsersByRole(UserRole role) {
    final key = role.name;
    partnerControllers[key]?.close();
    final ctrl = StreamController<List<User>>.broadcast();
    partnerControllers[key] = ctrl;
    return ctrl.stream;
  }

  @override
  Stream<List<ChatConversation>> watchUserConversations(String userId) {
    convControllers[userId]?.close();
    final ctrl = StreamController<List<ChatConversation>>.broadcast();
    convControllers[userId] = ctrl;
    return ctrl.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    messageControllers[conversationId]?.close();
    final ctrl = StreamController<List<ChatMessage>>.broadcast();
    messageControllers[conversationId] = ctrl;
    return ctrl.stream;
  }

  @override
  Future<void> sendMessage({
    required User sender,
    required String recipientId,
    required String message,
  }) async {
    sentCalls.add((sender.id, recipientId, message));
  }

  @override
  Future<void> markAllRead({
    required String conversationId,
    required String recipientId,
    Iterable<ChatMessage>? cachedMessages,
  }) async {
    markReadCalls.add((conversationId, recipientId));
  }

  Future<void> dispose() async {
    for (final c in partnerControllers.values) {
      await c.close();
    }
    for (final c in convControllers.values) {
      await c.close();
    }
    for (final c in messageControllers.values) {
      await c.close();
    }
  }
}

class _StubTaskProvider extends TaskProvider {
  @override
  void startPolling({int intervalSeconds = 5}) {}

  @override
  void stopPolling() {}

  @override
  Future<void> loadTasks() async {}
}

class _StubInventoryProvider extends InventoryProvider {
  @override
  Future<void> loadProducts() async {}
}

class _StubWorkerProvider extends WorkerProvider {
  @override
  Future<void> loadWorkers() async {}
}

class _StubVehicleProvider extends VehicleProvider {
  @override
  Future<void> loadVehicles() async {}
}

class _StubInboundProvider extends InboundProvider {
  @override
  Future<void> loadOrders() async {}
}

class _StubOutboundProvider extends OutboundProvider {
  @override
  Future<void> loadOrders() async {}
}

class _StubAdminWorkersProvider extends AdminWorkersProvider {
  @override
  Future<void> loadWorkers() async {}
}

class _StubActivityLogProvider extends ActivityLogProvider {
  @override
  Future<void> loadLogs() async {}
}

class _StubPresenceProvider extends PresenceProvider {
  @override
  Future<void> loadPresence() async {}
}

class _StubZoneProvider extends ZoneProvider {
  @override
  Future<void> loadZones() async {}
}

class _StubNotificationProvider extends NotificationProvider {
  @override
  Future<void> loadNotifications(String userId) async {}
}

class _StubAuthProvider extends ChangeNotifier implements AuthProvider {
  final User? _user;
  _StubAuthProvider(this._user);

  @override
  User? get currentUser => _user;

  @override
  bool get isLoggedIn => _user != null;

  @override
  String? get linkedPhoneNumber => _user?.phone;

  @override
  bool get hasLinkedPhone => (_user?.phone?.isNotEmpty ?? false);

  @override
  bool get isAdmin => _user?.role == UserRole.admin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

User _makeUser(String id, String name, UserRole role) => User(
      id: id,
      email: '$id@waresphere.test',
      name: name,
      role: role,
      isActive: true,
      createdAt: DateTime(2026, 12, 9),
    );

void main() {
  test('ChatConversation.directConversationId sorts UIDs canonically', () {
    expect(
      ChatConversation.directConversationId('workerZ', 'adminA'),
      'adminA_workerZ',
    );
    expect(
      ChatConversation.directConversationId('adminA', 'workerZ'),
      'adminA_workerZ',
    );
  });

  test('ChatProvider cancels listeners on sign-out and account switch and tracks unread counts', () async {
    final service = _FakeChatService();
    final prov = ChatProvider(service: service);

    final admin = _makeUser('admin1', 'Alice Admin', UserRole.admin);
    final worker1 = _makeUser('worker1', 'Bob Worker', UserRole.worker);
    final worker2 = _makeUser('worker2', 'Cara Worker', UserRole.worker);
    final convId = ChatConversation.directConversationId(admin.id, worker1.id);

    // 1. Admin signs in
    prov.bindAuth(admin);
    expect(prov.hasActiveListeners, isTrue);

    service.partnerControllers['worker']!.add([worker1]);
    service.convControllers[admin.id]!.add([
      ChatConversation(
        id: convId,
        participants: [admin.id, worker1.id],
        adminId: admin.id,
        workerId: worker1.id,
        lastMessage: 'Need forklift',
        lastSenderId: worker1.id,
        createdAt: DateTime(2026, 12, 9, 10, 0),
        updatedAt: DateTime(2026, 12, 9, 10, 0),
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(prov.activeMessageListenerCount, 1);
    expect(service.messageControllers[convId]!.hasListener, isTrue);

    // Worker sends 2 unread messages to admin; admin sent 1 unread to worker
    service.messageControllers[convId]!.add([
      ChatMessage(
        id: 'm1',
        conversationId: convId,
        senderId: worker1.id,
        recipientId: admin.id,
        senderName: worker1.name,
        isSenderAdmin: false,
        message: 'Hi',
        createdAt: DateTime(2026, 12, 9, 10, 1),
        isRead: false,
      ),
      ChatMessage(
        id: 'm2',
        conversationId: convId,
        senderId: worker1.id,
        recipientId: admin.id,
        senderName: worker1.name,
        isSenderAdmin: false,
        message: 'Need forklift',
        createdAt: DateTime(2026, 12, 9, 10, 2),
        isRead: false,
      ),
      ChatMessage(
        id: 'm3',
        conversationId: convId,
        senderId: admin.id,
        recipientId: worker1.id,
        senderName: admin.name,
        isSenderAdmin: true,
        message: 'On the way',
        createdAt: DateTime(2026, 12, 9, 10, 3),
        isRead: false,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(prov.unreadCountWithUser(worker1.id), 2);
    expect(prov.totalUnreadCount, 2);

    // Admin marks incoming messages read
    await prov.markConversationRead(convId);
    expect(service.markReadCalls, [(convId, admin.id)]);

    // 2. Account switch to worker2 cancels all previous listeners
    final oldPartnerCtrl = service.partnerControllers['worker']!;
    final oldConvCtrl = service.convControllers[admin.id]!;
    final oldMsgCtrl = service.messageControllers[convId]!;

    prov.bindAuth(worker2);
    await Future<void>.delayed(Duration.zero);

    expect(oldPartnerCtrl.hasListener, isFalse);
    expect(oldConvCtrl.hasListener, isFalse);
    expect(oldMsgCtrl.hasListener, isFalse);
    expect(prov.messagesForConversation(convId), isEmpty);
    expect(prov.totalUnreadCount, 0);
    expect(service.partnerControllers['admin']!.hasListener, isTrue);
    expect(service.convControllers[worker2.id]!.hasListener, isTrue);

    // 3. Sign-out cancels all active listeners
    final w2PartnerCtrl = service.partnerControllers['admin']!;
    final w2ConvCtrl = service.convControllers[worker2.id]!;
    prov.bindAuth(null);
    await Future<void>.delayed(Duration.zero);

    expect(prov.hasActiveListeners, isFalse);
    expect(w2PartnerCtrl.hasListener, isFalse);
    expect(w2ConvCtrl.hasListener, isFalse);

    prov.dispose();
    await service.dispose();
  });

  testWidgets('AdminChatListScreen shows unread count and ChatScreen shows read receipts & marks active chat read', (tester) async {
    final service = _FakeChatService();
    final admin = _makeUser('admin1', 'Alice Admin', UserRole.admin);
    final worker1 = _makeUser('worker1', 'Bob Worker', UserRole.worker);
    final convId = ChatConversation.directConversationId(admin.id, worker1.id);

    final authProv = _StubAuthProvider(admin);
    final chatProv = ChatProvider(service: service)..bindAuth(admin);

    service.partnerControllers['worker']!.add([worker1]);
    service.convControllers[admin.id]!.add([
      ChatConversation(
        id: convId,
        participants: [admin.id, worker1.id],
        adminId: admin.id,
        workerId: worker1.id,
        lastMessage: 'Box ready',
        lastSenderId: worker1.id,
        createdAt: DateTime(2026, 12, 9, 10, 0),
        updatedAt: DateTime(2026, 12, 9, 10, 0),
      ),
    ]);
    await tester.pump();

    service.messageControllers[convId]!.add([
      ChatMessage(
        id: 'm1',
        conversationId: convId,
        senderId: worker1.id,
        recipientId: admin.id,
        senderName: worker1.name,
        isSenderAdmin: false,
        message: 'Box ready',
        createdAt: DateTime(2026, 12, 9, 10, 1),
        isRead: false,
      ),
      ChatMessage(
        id: 'm2',
        conversationId: convId,
        senderId: admin.id,
        recipientId: worker1.id,
        senderName: admin.name,
        isSenderAdmin: true,
        message: 'Copy that',
        createdAt: DateTime(2026, 12, 9, 10, 2),
        isRead: true,
      ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProv),
          ChangeNotifierProvider<ChatProvider>.value(value: chatProv),
        ],
        child: const MaterialApp(home: AdminChatListScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Bob Worker'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // unread badge

    // Open ChatScreen directly with isActive: false (simulating hidden IndexedStack tab)
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProv),
          ChangeNotifierProvider<ChatProvider>.value(value: chatProv),
        ],
        child: MaterialApp(
          home: ChatScreen(
            conversationId: convId,
            recipientId: worker1.id,
            recipientName: worker1.name,
            isActive: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(service.markReadCalls, isEmpty);
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget); // read receipt icon

    // Activate ChatScreen -> marks incoming unread message as read
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProv),
          ChangeNotifierProvider<ChatProvider>.value(value: chatProv),
        ],
        child: MaterialApp(
          home: ChatScreen(
            conversationId: convId,
            recipientId: worker1.id,
            recipientName: worker1.name,
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(service.markReadCalls, [(convId, admin.id)]);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    chatProv.dispose();
    for (final c in service.partnerControllers.values) {
      c.close();
    }
    for (final c in service.convControllers.values) {
      c.close();
    }
    for (final c in service.messageControllers.values) {
      c.close();
    }
  });

  testWidgets('AdminDashboard Messages icon opens Messages and updates badge on worker unread and admin read', (tester) async {
    final service = _FakeChatService();
    final admin = _makeUser('admin1', 'Alice Admin', UserRole.admin);
    final worker1 = _makeUser('worker1', 'Bob Worker', UserRole.worker);
    final convId = ChatConversation.directConversationId(admin.id, worker1.id);

    final authProv = _StubAuthProvider(admin);
    final chatProv = ChatProvider(service: service)..bindAuth(admin);

    service.partnerControllers['worker']!.add([worker1]);
    service.convControllers[admin.id]!.add([
      ChatConversation(
        id: convId,
        participants: [admin.id, worker1.id],
        adminId: admin.id,
        workerId: worker1.id,
        lastMessage: '',
        lastSenderId: '',
        createdAt: DateTime(2026, 12, 9, 10, 0),
        updatedAt: DateTime(2026, 12, 9, 10, 0),
      ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: authProv),
          ChangeNotifierProvider<ChatProvider>.value(value: chatProv),
          ChangeNotifierProvider<TaskProvider>(create: (_) => _StubTaskProvider()),
          ChangeNotifierProvider<InventoryProvider>(create: (_) => _StubInventoryProvider()),
          ChangeNotifierProvider<WorkerProvider>(create: (_) => _StubWorkerProvider()),
          ChangeNotifierProvider<VehicleProvider>(create: (_) => _StubVehicleProvider()),
          ChangeNotifierProvider<InboundProvider>(create: (_) => _StubInboundProvider()),
          ChangeNotifierProvider<OutboundProvider>(create: (_) => _StubOutboundProvider()),
          ChangeNotifierProvider<AdminWorkersProvider>(create: (_) => _StubAdminWorkersProvider()),
          ChangeNotifierProvider<ActivityLogProvider>(create: (_) => _StubActivityLogProvider()),
          ChangeNotifierProvider<PresenceProvider>(create: (_) => _StubPresenceProvider()),
          ChangeNotifierProvider<ZoneProvider>(create: (_) => _StubZoneProvider()),
          ChangeNotifierProvider<NotificationProvider>(create: (_) => _StubNotificationProvider()),
        ],
        child: const MaterialApp(home: AdminDashboard()),
      ),
    );
    await tester.pump();

    // Initially zero unread messages -> icon visible, no badge count
    final messagesBtn = find.byIcon(Icons.chat_bubble_outline_rounded);
    expect(messagesBtn, findsOneWidget);
    expect(find.text('1'), findsNothing);

    // Worker sends an unread message -> live listener shows badge "1" on AdminDashboard
    final unreadMsg = ChatMessage(
      id: 'm1',
      conversationId: convId,
      senderId: worker1.id,
      recipientId: admin.id,
      senderName: worker1.name,
      isSenderAdmin: false,
      message: 'Forklift at dock 2',
      createdAt: DateTime(2026, 12, 9, 10, 1),
      isRead: false,
    );
    service.messageControllers[convId]!.add([unreadMsg]);
    await tester.pump();
    await tester.pump();

    expect(chatProv.totalUnreadCount, 1);
    // Both the Home AppBar button and Messages BottomNav tab show the unread badge.
    expect(find.text('1'), findsNWidgets(2));

    // Tap Messages icon -> opens AdminChatListScreen
    await tester.tap(messagesBtn);
    await tester.pumpAndSettle();
    expect(find.byType(AdminChatListScreen), findsOneWidget);

    // Admin opens worker chat -> marks unread message read and stream clears unread count
    await tester.tap(find.text('Bob Worker'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(service.markReadCalls, [(convId, admin.id)]);

    service.messageControllers[convId]!.add([
      unreadMsg.copyWith(isRead: true),
    ]);
    await tester.pump();
    await tester.pump();
    expect(chatProv.totalUnreadCount, 0);

    // Navigate back to AdminDashboard -> unread badge is gone
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(AdminDashboard), findsOneWidget);
    expect(find.text('1'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    chatProv.dispose();
    await service.dispose();
  });
}
