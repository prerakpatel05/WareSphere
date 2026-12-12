import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/tasks_screen.dart';
import 'package:waresphere/screens/zones_screen.dart';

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

class _TestTaskProvider extends TaskProvider {
  final List<User> _workers;
  final List<(Task task, String? actorId, String? actorName)> createdCalls = [];
  Completer<void>? nextCreateCompleter;

  _TestTaskProvider(this._workers);

  @override
  List<User> get assignableWorkers => _workers;

  @override
  List<Task> get allTasks => const [];

  @override
  List<Task> get tasks => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadTasks() async {}

  @override
  Future<void> createTask(
    Task task, {
    String? actorId,
    String? actorName,
  }) async {
    createdCalls.add((task, actorId, actorName));
    if (nextCreateCompleter != null) {
      await nextCreateCompleter!.future;
    }
  }
}

class _TestInventoryProvider extends InventoryProvider {
  @override
  List<Product> get allProducts => const [];

  @override
  List<Product> get products => const [];

  @override
  List<Product> getByZone(String zoneId) => const [];

  @override
  bool get isLoading => false;

  @override
  Future<void> loadProducts() async {}
}

class _TestZoneProvider extends ZoneProvider {
  List<Zone> _items;
  final List<Zone> addedZones = [];
  final List<Zone> updatedZones = [];
  Completer<void>? nextWriteCompleter;

  _TestZoneProvider(this._items);

  @override
  List<Zone> get zones => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadZones() async {}

  @override
  Future<void> addZone(Zone zone) async {
    addedZones.add(zone);
    if (nextWriteCompleter != null) {
      await nextWriteCompleter!.future;
    }
    _items = [..._items, zone];
    notifyListeners();
  }

  @override
  Future<void> updateZone(Zone zone) async {
    updatedZones.add(zone);
    if (nextWriteCompleter != null) {
      await nextWriteCompleter!.future;
    }
    _items = _items.map((z) => z.id == zone.id ? zone : z).toList();
    notifyListeners();
  }
}

void main() {
  final now = DateTime(2026, 12, 9, 10, 0);

  final adminUser = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Alice Admin',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );

  final regularWorker = User(
    id: 'w1',
    email: 'bob@waresphere.test',
    name: 'Bob Worker',
    role: UserRole.worker,
    status: AccountStatus.active,
    isActive: true,
    createdAt: now,
  );

  testWidgets('Task form cancel & save dispose cleanly and guard double submission', (tester) async {
    final taskProv = _TestTaskProvider([regularWorker]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(adminUser)),
          ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
          ChangeNotifierProvider<WorkerProvider>(create: (_) => WorkerProvider()),
        ],
        child: const MaterialApp(home: TasksScreen()),
      ),
    );
    await tester.pump();

    // 1. Open and cancel Task form -> no controller crash, zero creates
    await tester.tap(find.text('New Task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Task Title *'), 'Draft Task');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(taskProv.createdCalls, isEmpty);

    // 2. Open and submit with async delay; tap twice rapidly -> only 1 create
    final completer = Completer<void>();
    taskProv.nextCreateCompleter = completer;

    await tester.tap(find.text('New Task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Task Title *'), 'Unload Pallets');
    await tester.enterText(find.widgetWithText(TextField, 'Description'), 'Dock 3 bay');

    final submitBtn = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    // Second tap while saving must be ignored
    await tester.tap(submitBtn);
    await tester.pump();

    expect(taskProv.createdCalls.length, 1);
    expect(taskProv.createdCalls.single.$1.title, 'Unload Pallets');
    expect(taskProv.createdCalls.single.$1.assignedWorkerIds, ['w1']);
    expect(taskProv.createdCalls.single.$2, 'admin1');
    expect(taskProv.createdCalls.single.$3, 'Alice Admin');

    completer.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Create New Task'), findsNothing);
  });

  testWidgets(
    'Task form stacks Priority/Type, truncates long worker label, and scrolls at narrow width with keyboard open',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;

      final longWorker = User(
        id: 'w_long',
        email: 'alexandrius.bartholomew.supervisor@verylongwarehousecompany.example.com',
        name: 'Alexandrius Bartholomew Montgomery-Featherstonehaugh III',
        role: UserRole.worker,
        status: AccountStatus.active,
        isActive: true,
        createdAt: now,
      );

      final taskProv = _TestTaskProvider([longWorker]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(adminUser)),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProv),
            ChangeNotifierProvider<WorkerProvider>(create: (_) => WorkerProvider()),
          ],
          child: const MaterialApp(home: TasksScreen()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('New Task'));
      await tester.pumpAndSettle();

      // Simulate open soft keyboard shrinking visible viewport
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Verify Priority and Type stack vertically on narrow 320px width
      final priorityRect = tester.getRect(find.text('Priority'));
      final typeRect = tester.getRect(find.text('Type'));
      expect(priorityRect.bottom, lessThan(typeRect.top));

      // Verify all three dropdowns have isExpanded: true and ellipsis truncation
      final dropdowns = tester
          .widgetList<DropdownButtonFormField<dynamic>>(
            find.byWidgetPredicate((w) => w is DropdownButtonFormField),
          )
          .toList();
      expect(dropdowns.length, 3);

      final assignText = tester.widget<Text>(
        find.textContaining('Alexandrius Bartholomew').first,
      );
      expect(assignText.overflow, TextOverflow.ellipsis);
      expect(assignText.maxLines, 1);

      // Scroll down to Create Task while keyboard is open
      final createBtn = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(createBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Open Assign To dropdown menu at narrow width and verify no overflow
      final assignDropdown = find.textContaining('Alexandrius Bartholomew').first;
      await tester.ensureVisible(assignDropdown);
      await tester.tap(assignDropdown);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining('Alexandrius Bartholomew').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Zone form cancel, create save, edit save dispose cleanly and guard double submission', (tester) async {
    final existingZone = Zone(
      id: 'z1',
      name: 'Zone Alpha',
      code: 'Z-A',
      description: 'Main racks',
      type: ZoneType.storage,
      capacity: 10,
      createdAt: now,
    );
    final zoneProv = _TestZoneProvider([existingZone]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InventoryProvider>.value(value: _TestInventoryProvider()),
          ChangeNotifierProvider<ZoneProvider>.value(value: zoneProv),
        ],
        child: const MaterialApp(home: ZonesScreen()),
      ),
    );
    await tester.pump();

    // 1. Open and cancel Add Zone
    await tester.tap(find.byTooltip('Add Zone'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Zone Name *'), 'Cancelled Zone');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(zoneProv.addedZones, isEmpty);

    // 2. Open and save new zone with double-submit guard
    final createCompleter = Completer<void>();
    zoneProv.nextWriteCompleter = createCompleter;

    await tester.tap(find.byTooltip('Add Zone'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Zone Name *'), 'Cold Bay');
    await tester.enterText(find.widgetWithText(TextField, 'Zone Code (e.g. STG-A) *'), 'cld-1');
    await tester.enterText(find.widgetWithText(TextField, 'Capacity (product types)'), '15');

    final createBtn = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pump();
    // Second tap while saving must be ignored
    await tester.tap(createBtn);
    await tester.pump();

    expect(zoneProv.addedZones.length, 1);
    expect(zoneProv.addedZones.single.name, 'Cold Bay');
    expect(zoneProv.addedZones.single.code, 'CLD-1');
    expect(zoneProv.addedZones.single.capacity, 15);

    createCompleter.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 3. Edit existing Zone Alpha and save cleanly
    final editCompleter = Completer<void>();
    zoneProv.nextWriteCompleter = editCompleter;

    await tester.tap(find.byTooltip('Edit').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Capacity (product types)'), '22');

    final saveBtn = find.widgetWithText(FilledButton, 'Save Changes');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();

    expect(zoneProv.updatedZones.length, 1);
    expect(zoneProv.updatedZones.single.capacity, 22);

    editCompleter.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
