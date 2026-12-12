import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/inbound_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/inbound_screen.dart';
import 'package:waresphere/widgets/wms_drawer.dart';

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

class _TestVehicleProvider extends VehicleProvider {
  final List<Vehicle> _items;
  _TestVehicleProvider(this._items);

  @override
  List<Vehicle> get vehicles => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadVehicles() async {}
}

class _TestInboundProvider extends InboundProvider {
  List<InboundOrder> _items;
  final List<InboundOrder> createdOrders = [];
  final List<String> arrivalOrderIds = [];

  _TestInboundProvider(this._items);

  @override
  List<InboundOrder> get orders => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadOrders() async {}

  @override
  Future<void> createOrder(
    InboundOrder order, {
    String? actorId,
    String? actorName,
  }) async {
    createdOrders.add(order);
    _items = [order, ..._items];
    notifyListeners();
  }

  @override
  Future<void> recordArrival(
    String orderId, {
    String? actorId,
    String? actorName,
  }) async {
    final existing = _items.firstWhere((o) => o.id == orderId);
    if (existing.hasArrived) {
      throw StateError('Arrival has already been recorded for this order.');
    }
    arrivalOrderIds.add(orderId);
    _items = _items
        .map((o) => o.id == orderId
            ? o.copyWith(
                status: InboundStatus.received,
                actualArrival: DateTime(2026, 12, 9, 15, 20),
              )
            : o)
        .toList();
    notifyListeners();
  }
}

class _TestInventoryProvider extends InventoryProvider {
  final List<Product> _items;
  _TestInventoryProvider(this._items);

  @override
  List<Product> get allProducts => _items;

  @override
  List<Product> get products => _items;

  @override
  bool get isLoading => false;
}

class _TestZoneProvider extends ZoneProvider {
  @override
  List<Zone> get zones => const [];

  @override
  bool get isLoading => false;
}

void main() {
  final admin = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Alice Admin',
    role: UserRole.admin,
    isActive: true,
    createdAt: DateTime(2026, 12, 9),
  );

  testWidgets('WmsDrawer exposes Inbound destination at index 4', (tester) async {
    int? tappedIndex;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WmsDrawer(
              selectedIndex: 0,
              onItemSelected: (i) => tappedIndex = i,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Inbound'), findsOneWidget);
    await tester.tap(find.text('Inbound'));
    expect(tappedIndex, 4);
  });

  testWidgets('InboundScreen Add button creates vehicle-linked order and Record Arrival leaves inventory unchanged', (tester) async {
    final now = DateTime(2026, 12, 9, 12, 0);
    final vehicle = Vehicle(
      id: 'v1',
      name: 'Cargo Van 1',
      registrationNumber: 'MH-12-1234',
      type: VehicleType.van,
      capacity: 100,
      lastMaintenance: now,
      nextMaintenanceDue: now.add(const Duration(days: 30)),
      createdAt: now,
    );
    final product = Product(
      id: 'p1',
      name: 'Widget Box',
      sku: 'SKU-1',
      batchNumber: 'B1',
      quantity: 25,
      minStockLevel: 5,
      zoneId: 'z1',
      category: 'General',
      unitPrice: 10,
      supplierId: 'sup1',
      createdAt: now,
    );

    final vehProv = _TestVehicleProvider([vehicle]);
    final inboundProv = _TestInboundProvider([]);
    final invProv = _TestInventoryProvider([product]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<VehicleProvider>.value(value: vehProv),
          ChangeNotifierProvider<InboundProvider>.value(value: inboundProv),
          ChangeNotifierProvider<InventoryProvider>.value(value: invProv),
          ChangeNotifierProvider<ZoneProvider>.value(value: _TestZoneProvider()),
        ],
        child: const MaterialApp(home: InboundScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('No inbound orders'), findsOneWidget);

    // Tap AppBar Add button
    await tester.tap(find.byTooltip('Add Inbound Order'));
    await tester.pumpAndSettle();

    expect(find.text('Linked Vehicle *'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Supplier Name *'),
      'Acme Logistics',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item / Goods Name *'),
      'Widget Box',
    );
    await tester.ensureVisible(find.text('Create Inbound Order'));
    await tester.tap(find.text('Create Inbound Order'));
    await tester.pumpAndSettle();

    expect(inboundProv.createdOrders.length, 1);
    expect(inboundProv.createdOrders.first.vehicleId, 'v1');
    expect(find.text('Acme Logistics'), findsOneWidget);
    expect(find.text('Vehicle: Cargo Van 1 (MH-12-1234)'), findsOneWidget);
    expect(find.text('Record Arrival'), findsOneWidget);

    // Record arrival
    await tester.tap(find.text('Record Arrival'));
    await tester.pumpAndSettle();

    expect(inboundProv.arrivalOrderIds.length, 1);
    expect(find.text('RECEIVED'), findsOneWidget);
    expect(find.textContaining('Arrived:'), findsOneWidget);
    expect(find.text('Record Arrival'), findsNothing);
    // Inventory quantity untouched
    expect(invProv.allProducts.first.quantity, 25);
  });
}
