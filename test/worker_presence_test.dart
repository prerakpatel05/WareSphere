import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/main.dart' show buildPresenceProxyProvider;
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/worker_presence.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/screens/employee_monitor_screen.dart';

class _MutableStubAuthProvider extends ChangeNotifier implements AuthProvider {
  User? _user;

  @override
  User? get currentUser => _user;

  @override
  bool get isLoggedIn => _user != null;

  @override
  bool get isAdmin => _user?.role == UserRole.admin;

  void setUser(User? next) {
    _user = next;
    notifyListeners();
  }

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
  @override
  List<Task> get allTasks => const [];

  @override
  List<Task> get tasks => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadTasks() async {}
}

class _ClockPresenceProvider extends PresenceProvider {
  final Map<String, WorkerPresence> _records;
  DateTime _currentNow;

  _ClockPresenceProvider({
    required Map<String, WorkerPresence> records,
    required DateTime initialNow,
  })  : _records = records,
        _currentNow = initialNow,
        super(now: () => initialNow);

  @override
  DateTime currentTime() => _currentNow;

  void advanceClock(Duration delta) {
    _currentNow = _currentNow.add(delta);
  }

  @override
  WorkerPresence? presenceFor(String workerUid) => _records[workerUid];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadPresence() async {}
}

void main() {
  final baseTime = DateTime(2026, 12, 9, 10, 0);

  User makeWorker(String id, String name, {bool isActive = true, AccountStatus status = AccountStatus.active}) =>
      User(
        id: id,
        email: '$id@waresphere.test',
        name: name,
        role: UserRole.worker,
        status: status,
        isActive: isActive,
        createdAt: baseTime,
      );

  final adminUser = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Admin Lead',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: baseTime,
  );

  testWidgets(
    'EmployeeMonitorScreen shows Last seen on inactive update, Active now (<2m), No activity yet, and expires after 2m when no final update arrives',
    (tester) async {
      final wActive = makeWorker('w1', 'Alice Active');
      final wBackgrounded = makeWorker('w4', 'Dan Backgrounded');
      final wIdle = makeWorker('w2', 'Bob Idle');
      final wNever = makeWorker('w3', 'Cara Never');

      final presenceProv = _ClockPresenceProvider(
        initialNow: baseTime.add(const Duration(seconds: 90)), // 10:01:30
        records: {
          // 90s old online check-in at 10:01:30 -> "Active now" (fallback expiry tests later)
          'w1': WorkerPresence(
            uid: 'w1',
            name: 'Alice Active',
            status: WorkerPresence.statusOnline,
            lastHeartbeatAt: baseTime,
          ),
          // Backgrounded only 10s ago with status 'inactive' -> immediate "Last seen just now"
          'w4': WorkerPresence(
            uid: 'w4',
            name: 'Dan Backgrounded',
            status: WorkerPresence.statusInactive,
            lastHeartbeatAt: baseTime.add(const Duration(seconds: 80)),
          ),
          // 10m old at 10:01:30 -> "Last seen 10m ago"
          'w2': WorkerPresence(
            uid: 'w2',
            name: 'Bob Idle',
            lastHeartbeatAt: baseTime.subtract(const Duration(minutes: 8, seconds: 30)),
          ),
        },
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AdminWorkersProvider>.value(
              value: _TestAdminWorkersProvider([wActive, wBackgrounded, wIdle, wNever]),
            ),
            ChangeNotifierProvider<TaskProvider>.value(value: _TestTaskProvider()),
            ChangeNotifierProvider<PresenceProvider>.value(value: presenceProv),
          ],
          child: const MaterialApp(
            home: EmployeeMonitorScreen(refreshInterval: Duration(seconds: 10)),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Active now'), findsOneWidget);
      expect(find.text('Last seen just now'), findsOneWidget);
      final verticalList = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('No activity yet'),
        150,
        scrollable: verticalList,
      );
      await tester.pump();
      expect(find.text('Last seen 10m ago'), findsOneWidget);
      expect(find.text('No activity yet'), findsOneWidget);

      // Advance clock past the 2-minute threshold WITHOUT any Firestore update
      // (simulating force-close, battery loss, or network loss for w1).
      presenceProv.advanceClock(const Duration(seconds: 45)); // now 10:02:15 (w1 is 2m15s old)
      await tester.pump(const Duration(seconds: 10));

      await tester.scrollUntilVisible(
        find.text('Last seen 2m ago'),
        -150,
        scrollable: verticalList,
      );
      await tester.pump();
      expect(find.text('Active now'), findsNothing);
      expect(find.text('Last seen 2m ago'), findsOneWidget);
      expect(find.text('Last seen just now'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('No activity yet'),
        150,
        scrollable: verticalList,
      );
      await tester.pump();
      expect(find.text('Last seen 10m ago'), findsOneWidget);
      expect(find.text('No activity yet'), findsOneWidget);
    },
  );

  testWidgets(
    'PresenceProvider sends inactive immediately on background, active check-in on resume, and stops on deactivation, sign-out, and account switch',
    (tester) async {
      final events = <String>[];
      final w1 = makeWorker('w1', 'Worker One');
      final w2 = makeWorker('w2', 'Worker Two');
      final w1Deactivated = makeWorker(
        'w1',
        'Worker One',
        isActive: false,
        status: AccountStatus.inactive,
      );

      final prov = PresenceProvider(
        heartbeatInterval: const Duration(minutes: 1),
        presenceWriter: (worker, status) async {
          events.add('${worker.id}:$status');
        },
      );

      // 1. Bind active foreground worker -> immediate online check-in + 1m periodic timer
      prov.bindAuth(w1);
      await tester.pump();
      expect(events, ['w1:online']);
      expect(prov.hasHeartbeatTimer, isTrue);

      await tester.pump(const Duration(minutes: 1));
      expect(events, ['w1:online', 'w1:online']);

      await tester.pump(const Duration(minutes: 1));
      expect(events, ['w1:online', 'w1:online', 'w1:online']);

      // 2. App goes to background -> immediate inactive status & stops 1m timer
      prov.handleAppLifecycleState(AppLifecycleState.paused);
      await tester.pump();
      expect(prov.hasHeartbeatTimer, isFalse);
      expect(events, ['w1:online', 'w1:online', 'w1:online', 'w1:inactive']);

      // Additional background lifecycle states don't duplicate inactive writes; idle emits nothing
      prov.handleAppLifecycleState(AppLifecycleState.hidden);
      await tester.pump(const Duration(minutes: 3));
      expect(events, ['w1:online', 'w1:online', 'w1:online', 'w1:inactive']);

      // 3. App resumes -> immediate active check-in + 1m loop restarted
      prov.handleAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();
      expect(events, ['w1:online', 'w1:online', 'w1:online', 'w1:inactive', 'w1:online']);
      expect(prov.hasHeartbeatTimer, isTrue);

      await tester.pump(const Duration(minutes: 1));
      expect(events.last, 'w1:online');
      expect(events.length, 6);

      // 4. Account switch w1 -> w2 -> old timer stopped, w2 sends immediately & periodically
      prov.bindAuth(w2);
      await tester.pump();
      expect(events.last, 'w2:online');
      await tester.pump(const Duration(minutes: 1));
      expect(events.sublist(6), ['w2:online', 'w2:online']);

      // 5. Deactivation stops heartbeats immediately (both via inactive profile or null)
      prov.bindAuth(w1Deactivated);
      await tester.pump();
      expect(prov.hasHeartbeatTimer, isFalse);
      expect(prov.boundUserId, isNull);
      final countBeforeIdle = events.length;
      await tester.pump(const Duration(minutes: 2));
      expect(events.length, countBeforeIdle);

      // 6. Re-bind w2 then sign out (null) -> stops heartbeats
      prov.bindAuth(w2);
      await tester.pump();
      expect(events.length, countBeforeIdle + 1);
      prov.bindAuth(null);
      await tester.pump();
      expect(prov.hasHeartbeatTimer, isFalse);
      await tester.pump(const Duration(minutes: 2));
      expect(events.length, countBeforeIdle + 1);

      prov.dispose();
    },
  );

  test('PresenceProvider clears state and ignores unauthorized/non-active users', () {
    final sentHeartbeats = <String>[];
    final pendingWorker = makeWorker(
      'wPend',
      'Pending',
      isActive: false,
      status: AccountStatus.pending,
    );
    final prov = PresenceProvider(
      heartbeatWriter: (worker) async {
        sentHeartbeats.add(worker.id);
      },
    );

    prov.bindAuth(pendingWorker);
    expect(prov.hasHeartbeatTimer, isFalse);
    expect(prov.hasAdminListener, isFalse);
    expect(sentHeartbeats, isEmpty);

    // Ensure heartbeat payload uses server timestamps and never touches activity logs
    final payload = WorkerPresence.heartbeatData(uid: 'w1', name: 'Worker One');
    expect(payload['uid'], 'w1');
    expect(payload['status'], 'online');
    expect(payload.containsKey('lastHeartbeatAt'), isTrue);
    expect(payload.containsKey('updatedAt'), isTrue);

    final bgPayload = WorkerPresence.heartbeatData(
      uid: 'w1',
      name: 'Worker One',
      status: WorkerPresence.statusInactive,
    );
    expect(bgPayload['status'], 'inactive');

    // Verify WorkerPresence thresholds & inactive override
    expect(
      WorkerPresence(
        uid: 'w1',
        name: 'Worker One',
        status: WorkerPresence.statusInactive,
        lastHeartbeatAt: baseTime,
      ).statusLabel(baseTime.add(const Duration(seconds: 5))),
      'Last seen just now',
    );
    expect(
      WorkerPresence(
        uid: 'w1',
        name: 'Worker One',
        lastHeartbeatAt: baseTime,
      ).statusLabel(baseTime.add(const Duration(seconds: 119))),
      'Active now',
    );
    expect(
      WorkerPresence(
        uid: 'w1',
        name: 'Worker One',
        lastHeartbeatAt: baseTime,
      ).statusLabel(baseTime.add(const Duration(minutes: 2))),
      'Last seen 2m ago',
    );
    expect(
      const WorkerPresence(uid: 'w1', name: 'Worker One').statusLabel(baseTime),
      'No activity yet',
    );

    // Non-admin user also never runs admin listener
    expect(adminUser.role, UserRole.admin);
    prov.dispose();
  });

  testWidgets(
    'buildPresenceProxyProvider binds immediately on worker sign-in before any lifecycle event',
    (tester) async {
      final sentHeartbeats = <String>[];
      final auth = _MutableStubAuthProvider();
      final w1 = makeWorker('w_eager_1', 'Eager Worker');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            buildPresenceProxyProvider(
              create: () => PresenceProvider(
                heartbeatWriter: (worker) async {
                  sentHeartbeats.add(worker.id);
                },
              ),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (ctx) {
                // Intentionally watch only AuthProvider; never read PresenceProvider
                // and never dispatch AppLifecycleState events.
                final user = ctx.watch<AuthProvider>().currentUser;
                return Scaffold(
                  body: Text(user?.name ?? 'Signed out'),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(sentHeartbeats, isEmpty);

      // Worker signs in -> eager ProxyProvider immediately binds & sends heartbeat
      auth.setUser(w1);
      await tester.pump();

      expect(find.text('Eager Worker'), findsOneWidget);
      expect(sentHeartbeats, ['w_eager_1']);

      // Continues periodic 1-minute heartbeats without any background/resume event
      await tester.pump(const Duration(minutes: 1));
      expect(sentHeartbeats, ['w_eager_1', 'w_eager_1']);

      // Sign out cleanly cancels timer
      auth.setUser(null);
      await tester.pump();
    },
  );

  test('PresenceProvider logs Firebase heartbeat errors in debug without personal data', () async {
    final logged = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logged.add(message);
    };

    final worker = makeWorker('uid_private_99', 'Secret Worker Name');
    final prov = PresenceProvider(
      heartbeatWriter: (_) async {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Denied write for uid_private_99 / uid_private_99@waresphere.test',
        );
      },
    );

    try {
      prov.bindAuth(worker);
      await Future<void>.delayed(Duration.zero);

      expect(
        logged,
        contains('Presence heartbeat failed (cloud_firestore/permission-denied)'),
      );
      for (final msg in logged) {
        expect(msg.contains(worker.id), isFalse);
        expect(msg.contains(worker.email), isFalse);
        expect(msg.contains(worker.name), isFalse);
      }
    } finally {
      prov.dispose();
      debugPrint = originalDebugPrint;
    }
  });
}
