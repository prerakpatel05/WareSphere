import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/outbound_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/outbound_screen.dart';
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

class _TestOutboundProvider extends OutboundProvider {
  List<OutboundOrder> _items;
  final List<OutboundOrder> createdOrders = [];
  final List<String> departedOrderIds = [];

  _TestOutboundProvider(this._items);

  @override
  List<OutboundOrder> get orders => _items;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadOrders() async {}

  @override
  Future<void> createOrder(
    OutboundOrder order, {
    String? actorId,
    String? actorName,
  }) async {
    createdOrders.add(order);
    _items = [order, ..._items];
    notifyListeners();
  }

  @override
  Future<void> recordDeparture(
    String orderId, {
    String? actorId,
    String? actorName,
  }) async {
    final existing = _items.firstWhere((o) => o.id == orderId);
    if (existing.hasDeparted) {
      throw StateError('Departure has already been recorded for this order.');
    }
    departedOrderIds.add(orderId);
    _items = _items
        .map((o) => o.id == orderId
            ? o.copyWith(
                status: OutboundStatus.dispatched,
                actualDispatch: DateTime(2026, 12, 9, 16, 0),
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

  testWidgets('WmsDrawer exposes Inbound at index 4 and Outbound at index 5', (tester) async {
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
    expect(find.text('Outbound'), findsOneWidget);
    await tester.tap(find.text('Inbound'));
    expect(tappedIndex, 4);
    await tester.tap(find.text('Outbound'));
    expect(tappedIndex, 5);
  });

  testWidgets('OutboundScreen Add button creates vehicle-linked order and Record Departure leaves inventory unchanged', (tester) async {
    final now = DateTime(2026, 12, 9, 12, 0);
    final vehicle = Vehicle(
      id: 'v1',
      name: 'Dispatch Truck 1',
      registrationNumber: 'MH-12-5678',
      type: VehicleType.truck,
      capacity: 300,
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
    final outboundProv = _TestOutboundProvider([]);
    final invProv = _TestInventoryProvider([product]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: _StubAuthProvider(admin)),
          ChangeNotifierProvider<VehicleProvider>.value(value: vehProv),
          ChangeNotifierProvider<OutboundProvider>.value(value: outboundProv),
          ChangeNotifierProvider<InventoryProvider>.value(value: invProv),
          ChangeNotifierProvider<ZoneProvider>.value(value: _TestZoneProvider()),
        ],
        child: const MaterialApp(home: OutboundScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('No outbound orders'), findsOneWidget);

    await tester.tap(find.byTooltip('Create Outbound Order'));
    await tester.pumpAndSettle();

    expect(find.text('Linked Vehicle *'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Customer Name *'),
      'Beta Retail',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Delivery Address *'),
      '42 Harbor Blvd',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item / Goods Name *'),
      'Widget Box',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Create Outbound Order'));
    await tester.tap(find.widgetWithText(FilledButton, 'Create Outbound Order'));
    await tester.pumpAndSettle();

    expect(outboundProv.createdOrders.length, 1);
    expect(outboundProv.createdOrders.first.vehicleId, 'v1');
    expect(find.text('Beta Retail'), findsOneWidget);
    expect(find.text('Vehicle: Dispatch Truck 1 (MH-12-5678)'), findsOneWidget);
    expect(find.text('Record Departure'), findsOneWidget);

    await tester.tap(find.text('Record Departure'));
    await tester.pumpAndSettle();

    expect(outboundProv.departedOrderIds.length, 1);
    expect(find.text('DISPATCHED'), findsOneWidget);
    expect(find.textContaining('Departed:'), findsOneWidget);
    expect(find.text('Record Departure'), findsNothing);
    // Inventory quantity untouched
    expect(invProv.allProducts.first.quantity, 25);
  });
}
