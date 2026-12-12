import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/screens/admin_workers_screen.dart';
import 'package:waresphere/screens/login_screen.dart';

class _TestAdminWorkersProvider extends AdminWorkersProvider {
  final List<User> _items;
  final List<String> approved = [];
  final List<String> deactivated = [];
  final List<String> reactivated = [];

  _TestAdminWorkersProvider(this._items);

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

  @override
  Future<void> approveWorker(String workerUid) async {
    approved.add(workerUid);
  }

  @override
  Future<void> deactivateWorker(String workerUid) async {
    deactivated.add(workerUid);
  }

  @override
  Future<void> reactivateWorker(String workerUid) async {
    reactivated.add(workerUid);
  }
}

void main() {
  test('User.fromFirestore preserves legacy active accounts and handles pending/inactive', () {
    final legacyAdmin = User.fromFirestore(
      'admin1',
      {
        'email': 'admin@warehouse.com',
        'name': 'Admin',
        'role': 'admin',
        'isActive': true,
      },
    );
    expect(legacyAdmin.role, UserRole.admin);
    expect(legacyAdmin.status, AccountStatus.active);
    expect(legacyAdmin.isActive, isTrue);

    final pending = User.fromFirestore(
      'wPending',
      {
        'email': 'p@warehouse.com',
        'name': 'Pending Worker',
        'role': 'worker',
        'status': 'pending',
        'isActive': false,
      },
      requireActive: false,
    );
    expect(pending.status, AccountStatus.pending);
    expect(pending.isActive, isFalse);

    expect(
      () => User.fromFirestore(
        'wPending',
        {
          'email': 'p@warehouse.com',
          'name': 'Pending Worker',
          'role': 'worker',
          'status': 'pending',
          'isActive': false,
        },
        requireActive: true,
      ),
      throwsFormatException,
    );
  });

  test('AuthProvider live profile stream activates pending user and clears session on deactivation', () async {
    final auth = AuthProvider();
    final ctrl = StreamController<User?>.broadcast();
    auth.bindProfileStreamForTest('w1', ctrl.stream);

    // 1. Pending user cannot access active session
    ctrl.add(User(
      id: 'w1',
      email: 'w1@waresphere.test',
      name: 'New Worker',
      role: UserRole.worker,
      status: AccountStatus.pending,
      isActive: false,
      createdAt: DateTime(2026, 12, 9),
    ));
    await Future<void>.delayed(Duration.zero);
    expect(auth.isLoggedIn, isFalse);
    expect(auth.currentUser, isNull);
    expect(auth.isPendingApproval, isTrue);

    // 2. Admin approves -> becomes active without signing in again
    ctrl.add(User(
      id: 'w1',
      email: 'w1@waresphere.test',
      name: 'New Worker',
      role: UserRole.worker,
      status: AccountStatus.active,
      isActive: true,
      createdAt: DateTime(2026, 12, 9),
    ));
    await Future<void>.delayed(Duration.zero);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.currentUser?.id, 'w1');
    expect(auth.isPendingApproval, isFalse);
    expect(auth.isDeactivated, isFalse);

    // 3. Admin deactivates -> currentUser clears immediately so ProxyProviders stop listeners
    ctrl.add(User(
      id: 'w1',
      email: 'w1@waresphere.test',
      name: 'New Worker',
      role: UserRole.worker,
      status: AccountStatus.inactive,
      isActive: false,
      createdAt: DateTime(2026, 12, 9),
    ));
    await Future<void>.delayed(Duration.zero);
    expect(auth.isLoggedIn, isFalse);
    expect(auth.currentUser, isNull);
    expect(auth.isDeactivated, isTrue);

    auth.dispose();
    await ctrl.close();
  });

  testWidgets('AdminWorkersScreen filters Pending/Active/Inactive and triggers approve/deactivate/reactivate', (tester) async {
    final now = DateTime(2026, 12, 9);
    final prov = _TestAdminWorkersProvider([
      User(
        id: 'wPend',
        email: 'pend@waresphere.test',
        name: 'Paula Pending',
        role: UserRole.worker,
        status: AccountStatus.pending,
        isActive: false,
        createdAt: now,
      ),
      User(
        id: 'wAct',
        email: 'act@waresphere.test',
        name: 'Alan Active',
        role: UserRole.worker,
        status: AccountStatus.active,
        isActive: true,
        createdAt: now,
      ),
      User(
        id: 'wInact',
        email: 'inact@waresphere.test',
        name: 'Ian Inactive',
        role: UserRole.worker,
        status: AccountStatus.inactive,
        isActive: false,
        createdAt: now,
      ),
    ]);

    await tester.pumpWidget(
      ChangeNotifierProvider<AdminWorkersProvider>.value(
        value: prov,
        child: const MaterialApp(home: AdminWorkersScreen()),
      ),
    );
    await tester.pump();

    // Pending tab default
    expect(find.text('Paula Pending'), findsOneWidget);
    await tester.tap(find.text('Approve'));
    await tester.pump();
    expect(prov.approved, ['wPend']);

    // Switch to Active
    await tester.tap(find.text('Active'));
    await tester.pump();
    expect(find.text('Alan Active'), findsOneWidget);
    await tester.tap(find.text('Deactivate'));
    await tester.pump();
    expect(prov.deactivated, ['wAct']);

    // Switch to Inactive
    await tester.tap(find.text('Inactive'));
    await tester.pump();
    expect(find.text('Ian Inactive'), findsOneWidget);
    await tester.tap(find.text('Reactivate'));
    await tester.pump();
    expect(prov.reactivated, ['wInact']);
  });

  testWidgets('LoginScreen exposes Create Worker Account button opening SignupScreen', (tester) async {
    final auth = AuthProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Create Worker Account'), findsOneWidget);
    await tester.tap(find.text('Create Worker Account'));
    await tester.pumpAndSettle();

    expect(find.text('Worker Sign Up'), findsOneWidget);
    auth.dispose();
  });
}
