import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the inventory (products) state with polling and updatedAt timestamps.
class InventoryProvider extends ChangeNotifier {
  List<Product> _products = [];
  bool _isLoading = false;
  String? _error;
  String _searchQuery = '';
  String? _filterCategory;
  Timer? _pollTimer;
  // Guards notifyListeners() from firing after dispose (e.g. mid-poll async gap)
  bool _isDisposed = false;

  List<Product> get products => _applyFilters(_products);
  List<Product> get allProducts => _products;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  String? get filterCategory => _filterCategory;

  List<Product> get lowStockProducts => _products.where((p) => p.isLowStock).toList();
  int get lowStockCount => lowStockProducts.length;

  List<String> get categories {
    final cats = _products.map((p) => p.category).toSet().toList();
    cats.sort();
    return cats;
  }

  List<Product> getByZone(String zoneId) =>
      _products.where((p) => p.zoneId == zoneId).toList();

  // ── Polling ──────────────────────────────────────────────────────────────

  void startPolling({int intervalSeconds = 5}) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(Duration(seconds: intervalSeconds), (_) => _silentRefresh());
  }

  void stopPolling() { _pollTimer?.cancel(); _pollTimer = null; }

  Future<void> _silentRefresh() async {
    if (_isDisposed) return;
    try {
      final fresh = await DataService.instance.getProducts();
      if (_isDisposed) return; // check again after the await gap
      if (fresh.length != _products.length) {
        _products = fresh;
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  Future<void> loadProducts() async {
    if (_isDisposed) return;
    _isLoading = true;
    notifyListeners();
    try {
      _products = await DataService.instance.getProducts();
      _error = null;
    } catch (e) {
      _error = 'Failed to load inventory.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addProduct(Product product, {String? actorId, String? actorName}) async {
    final stamped = product.copyWith(updatedAt: DateTime.now());
    await DataService.instance.addProduct(stamped);

    if (stamped.isLowStock) {
      await DataService.instance.addNotification(AppNotification(
        id: generateId(), title: '⚠️ Low Stock Alert',
        body: '${stamped.name} is below minimum stock level',
        type: NotificationType.lowStock, createdAt: DateTime.now(),
        targetUserId: '', relatedEntityId: stamped.id, relatedEntityType: 'inventory',
      ));
    }

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(), actorId: actorId, actorName: actorName,
        action: 'Added product "${stamped.name}" (SKU: ${stamped.sku})',
        entityType: ActivityEntityType.inventory, entityId: stamped.id,
        entityName: stamped.name, timestamp: DateTime.now(),
      ));
    }
    await loadProducts();
  }

  Future<void> updateProduct(Product updated, {String? actorId, String? actorName}) async {
    final stamped = updated.copyWith(updatedAt: DateTime.now());
    await DataService.instance.updateProduct(stamped);

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(), actorId: actorId, actorName: actorName,
        action: 'Updated product "${stamped.name}"',
        entityType: ActivityEntityType.inventory, entityId: stamped.id,
        entityName: stamped.name, timestamp: DateTime.now(),
      ));
    }
    await loadProducts();
  }

  /// Increase or decrease quantity by [delta] (+/-).
  Future<void> adjustQuantity(String productId, int delta, {String? actorId, String? actorName}) async {
    final product = _products.firstWhere((p) => p.id == productId);
    final newQty = (product.quantity + delta).clamp(0, 99999);
    await updateProduct(product.copyWith(quantity: newQty, updatedAt: DateTime.now()),
        actorId: actorId, actorName: actorName);
  }

  Future<void> deleteProduct(String productId, {String? actorId, String? actorName}) async {
    final product = _products.firstWhere((p) => p.id == productId);
    await DataService.instance.deleteProduct(productId);

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(), actorId: actorId, actorName: actorName,
        action: 'Deleted product "${product.name}"',
        entityType: ActivityEntityType.inventory, entityId: productId,
        entityName: product.name, timestamp: DateTime.now(),
      ));
    }
    await loadProducts();
  }

  void setSearchQuery(String q) { _searchQuery = q; notifyListeners(); }
  void setFilterCategory(String? cat) { _filterCategory = cat; notifyListeners(); }
  void clearFilters() { _searchQuery = ''; _filterCategory = null; notifyListeners(); }

  List<Product> _applyFilters(List<Product> products) {
    return products.where((p) {
      if (_filterCategory != null && p.category != _filterCategory) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!p.name.toLowerCase().contains(q) && !p.sku.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (a.isLowStock && !b.isLowStock) return -1;
        if (!a.isLowStock && b.isLowStock) return 1;
        return a.name.compareTo(b.name);
      });
  }
}
