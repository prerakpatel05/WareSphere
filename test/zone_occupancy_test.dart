import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/worker_zones_screen.dart';
import 'package:waresphere/screens/zones_screen.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';

class _TestInventoryProvider extends InventoryProvider {
  List<Product> _items;
  _TestInventoryProvider(this._items);

  @override
  List<Product> get allProducts => _items;

  @override
  List<Product> get products => _items;

  @override
  List<Product> getByZone(String zoneId) =>
      _items.where((p) => p.zoneId == zoneId).toList();

  @override
  Future<void> loadProducts() async {}

  void setProducts(List<Product> next) {
    _items = next;
    notifyListeners();
  }
}

class _TestZoneProvider extends ZoneProvider {
  final List<Zone> _items;
  _TestZoneProvider(this._items);

  @override
  List<Zone> get zones => _items;

  @override
  Future<void> loadZones() async {}
}

Product _makeProduct({
  required String id,
  required String zoneId,
  required int quantity,
  String? sku,
  String batchNumber = 'B1',
}) {
  final now = DateTime(2026, 12, 9);
  return Product(
    id: id,
    name: 'Item $id',
    sku: sku ?? 'SKU-$id',
    batchNumber: batchNumber,
    quantity: quantity,
    minStockLevel: 2,
    zoneId: zoneId,
    category: 'General',
    unitPrice: 100,
    supplierId: 'sup1',
    createdAt: now,
  );
}

Zone _makeZone({
  required String id,
  required String name,
  required String code,
  required int capacity,
}) {
  return Zone(
    id: id,
    name: name,
    code: code,
    type: ZoneType.storage,
    capacity: capacity,
    currentOccupancy: 999, // Intentionally stale to prove live product sum is used
    createdAt: DateTime(2026, 12, 9),
  );
}

void main() {
  test('Zone.computeOccupancy counts distinct SKUs, deduplicates batches, unclamps %, clamps bar, sets color', () {
    final zone = _makeZone(id: 'z1', name: 'Zone A', code: 'STG-A', capacity: 10);

    // 1 SKU with Qty 11 -> 1/10 product types, 10% bar, green
    final oneSku = zone.computeOccupancy([
      _makeProduct(id: 'p1', zoneId: 'z1', sku: 'SKU-A', quantity: 11),
      _makeProduct(id: 'p99', zoneId: 'z2', sku: 'SKU-OTHER', quantity: 20), // ignored
    ]);
    expect(oneSku.distinctSkus, 1);
    expect(oneSku.counterLabel, '1/10 product types');
    expect(oneSku.percentage, closeTo(10.0, 1e-9));
    expect(oneSku.percentageLabel, '10% full');
    expect(oneSku.barValue, 0.1);
    expect(zoneOccupancyColor(oneSku.status), WareSphereColors.success);

    // Qty 11 -> 8 keeps 1/10 and 10% bar
    final reducedQty = zone.computeOccupancy([
      _makeProduct(id: 'p1', zoneId: 'z1', sku: 'SKU-A', quantity: 8),
    ]);
    expect(reducedQty.counterLabel, '1/10 product types');
    expect(reducedQty.barValue, 0.1);

    // Multiple batches of same SKU count once
    final multiBatch = zone.computeOccupancy([
      _makeProduct(id: 'p1', zoneId: 'z1', sku: 'SKU-A', batchNumber: 'B1', quantity: 8),
      _makeProduct(id: 'p2', zoneId: 'z1', sku: ' sku-a ', batchNumber: 'B2', quantity: 5),
    ]);
    expect(multiBatch.distinctSkus, 1);
    expect(multiBatch.counterLabel, '1/10 product types');
    expect(multiBatch.barValue, 0.1);

    // Adding a second SKU raises it to 20%
    final twoSkus = zone.computeOccupancy([
      _makeProduct(id: 'p1', zoneId: 'z1', sku: 'SKU-A', batchNumber: 'B1', quantity: 8),
      _makeProduct(id: 'p2', zoneId: 'z1', sku: 'SKU-A', batchNumber: 'B2', quantity: 5),
      _makeProduct(id: 'p3', zoneId: 'z1', sku: 'SKU-B', quantity: 4),
    ]);
    expect(twoSkus.distinctSkus, 2);
    expect(twoSkus.counterLabel, '2/10 product types');
    expect(twoSkus.percentageLabel, '20% full');
    expect(twoSkus.barValue, 0.2);

    // 8 distinct SKUs -> orange (near capacity)
    final near = zone.computeOccupancy([
      for (var i = 1; i <= 8; i++)
        _makeProduct(id: 'p$i', zoneId: 'z1', sku: 'SKU-$i', quantity: 1),
    ]);
    expect(near.counterLabel, '8/10 product types');
    expect(near.percentageLabel, '80% full');
    expect(near.barValue, 0.8);
    expect(zoneOccupancyColor(near.status), WareSphereColors.mustard);

    // 11 distinct SKUs -> 11/10 product types, 110% full, clamped bar 1.0, red
    final over = zone.computeOccupancy([
      for (var i = 1; i <= 11; i++)
        _makeProduct(id: 'p$i', zoneId: 'z1', sku: 'SKU-$i', quantity: 1),
    ]);
    expect(over.counterLabel, '11/10 product types');
    expect(over.percentage, closeTo(110.0, 1e-9));
    expect(over.percentageLabel, '110% full');
    expect(over.barValue, 1.0);
    expect(zoneOccupancyColor(over.status), WareSphereColors.error);
  });

  for (final screenCase in [
    ('Admin ZonesScreen', const ZonesScreen()),
    ('Worker WorkerZonesScreen', const WorkerZonesScreen()),
  ]) {
    testWidgets('${screenCase.$1} counts distinct SKUs live on qty change, batch add, SKU add, and move', (tester) async {
      final zoneA = _makeZone(id: 'zA', name: 'Zone Alpha', code: 'Z-A', capacity: 10);
      final zoneB = _makeZone(id: 'zB', name: 'Zone Beta', code: 'Z-B', capacity: 10);

      final invProv = _TestInventoryProvider([
        _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', quantity: 11),
      ]);
      final zoneProv = _TestZoneProvider([zoneA, zoneB]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<InventoryProvider>.value(value: invProv),
            ChangeNotifierProvider<ZoneProvider>.value(value: zoneProv),
          ],
          child: MaterialApp(home: screenCase.$2),
        ),
      );
      await tester.pump();

      // 1 SKU with Qty 11 -> 1/10 product types, 10% bar (green)
      expect(find.text('1/10 product types'), findsOneWidget);
      expect(find.textContaining('10% full'), findsOneWidget);
      expect(find.text('0/10 product types'), findsOneWidget);
      final barsInitial = tester
          .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .toList();
      expect(barsInitial[0].value, 0.1);
      expect(barsInitial[0].color, WareSphereColors.success);
      expect(barsInitial[1].value, 0.0);

      // Quantity changes: 11 -> 8 leaves bar at 10%
      invProv.setProducts([
        _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', quantity: 8),
      ]);
      await tester.pump();
      expect(find.text('1/10 product types'), findsOneWidget);
      expect(find.textContaining('10% full'), findsOneWidget);
      final barsQty = tester
          .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .toList();
      expect(barsQty[0].value, 0.1);

      // Second batch of same SKU still counts once (1/10, 10%)
      invProv.setProducts([
        _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B1', quantity: 8),
        _makeProduct(id: 'p2', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B2', quantity: 5),
      ]);
      await tester.pump();
      expect(find.text('1/10 product types'), findsOneWidget);
      expect(
        tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).first.value,
        0.1,
      );

      // Adding second SKU raises bar to 20%
      invProv.setProducts([
        _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B1', quantity: 8),
        _makeProduct(id: 'p2', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B2', quantity: 5),
        _makeProduct(id: 'p3', zoneId: 'zA', sku: 'SKU-B', quantity: 4),
      ]);
      await tester.pump();
      expect(find.text('2/10 product types'), findsOneWidget);
      expect(find.textContaining('20% full'), findsOneWidget);
      final barsTwoSkus = tester
          .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .toList();
      expect(barsTwoSkus[0].value, 0.2);

      // Moving SKU-B from Zone Alpha to Zone Beta updates both zones to 1/10 (10%)
      invProv.setProducts([
        _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B1', quantity: 8),
        _makeProduct(id: 'p2', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B2', quantity: 5),
        _makeProduct(id: 'p3', zoneId: 'zB', sku: 'SKU-B', quantity: 4),
      ]);
      await tester.pump();
      expect(find.text('1/10 product types'), findsNWidgets(2));
      final barsMoved = tester
          .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .toList();
      expect(barsMoved[0].value, 0.1);
      expect(barsMoved[1].value, 0.1);
    });
  }

  testWidgets('Admin zone form uses Capacity (product types) label', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InventoryProvider>.value(value: _TestInventoryProvider([])),
          ChangeNotifierProvider<ZoneProvider>.value(value: _TestZoneProvider([])),
        ],
        child: const MaterialApp(home: ZonesScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Add Zone'));
    await tester.pumpAndSettle();

    expect(find.text('Capacity (product types)'), findsOneWidget);
  });

  testWidgets('WorkerZonesScreen keeps each product quantity visible in its row', (tester) async {
    final zoneA = _makeZone(id: 'zA', name: 'Zone Alpha', code: 'Z-A', capacity: 10);
    final invProv = _TestInventoryProvider([
      _makeProduct(id: 'p1', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B1', quantity: 11),
      _makeProduct(id: 'p2', zoneId: 'zA', sku: 'SKU-A', batchNumber: 'B2', quantity: 5),
    ]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InventoryProvider>.value(value: invProv),
          ChangeNotifierProvider<ZoneProvider>.value(value: _TestZoneProvider([zoneA])),
        ],
        child: const MaterialApp(home: WorkerZonesScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Zone Alpha'));
    await tester.pumpAndSettle();

    expect(find.text('SKU: SKU-A • Qty: 11'), findsOneWidget);
    expect(find.text('SKU: SKU-A • Qty: 5'), findsOneWidget);
  });
}
