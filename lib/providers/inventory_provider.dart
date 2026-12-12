import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the inventory (products) state via real-time Firestore listeners
/// and atomic transactions for stock adjustments.
class InventoryProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  InventoryProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<Product> _products = [];
  bool _isLoading = false;
  String? _error;
  String _searchQuery = '';
  String? _filterCategory;

  String? _boundUserId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _productsSub;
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

  // ── Live Listener Binding ────────────────────────────────────────────────

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null) {
      if (_boundUserId == null && _products.isEmpty) return;
      _productsSub?.cancel();
      _productsSub = null;
      _boundUserId = null;
      _products = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && _productsSub != null) return;

    _productsSub?.cancel();
    _boundUserId = user.id;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _productsSub = _firestore.collection('products').snapshots().listen(
      (snap) {
        if (_isDisposed) return;
        _products = snap.docs
            .map((doc) => Product.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed) return;
        _isLoading = false;
        _error = 'Failed to stream inventory.';
        notifyListeners();
      },
    );
  }

  /// Kept for caller compatibility — Firestore snapshots update in real time.
  void startPolling({int intervalSeconds = 5}) {}

  /// Kept for caller compatibility.
  void stopPolling() {}

  @override
  void dispose() {
    _isDisposed = true;
    _productsSub?.cancel();
    super.dispose();
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  Future<void> loadProducts() async {
    if (_isDisposed || _boundUserId == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('products').get();
      if (_isDisposed) return;
      _products = snap.docs
          .map((doc) => Product.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _error = null;
    } catch (_) {
      _error = 'Failed to load inventory.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addProduct(Product product, {String? actorId, String? actorName}) async {
    if (product.quantity < 0) {
      throw ArgumentError('Stock quantity cannot be negative.');
    }
    await _firestore
        .collection('products')
        .doc(product.id)
        .set(product.toFirestoreCreate());

    if (product.isLowStock) {
      await DataService.instance.addNotification(AppNotification(
        id: generateId(),
        title: '⚠️ Low Stock Alert',
        body: '${product.name} is below minimum stock level',
        type: NotificationType.lowStock,
        createdAt: DateTime.now(),
        targetUserId: '',
        relatedEntityId: product.id,
        relatedEntityType: 'inventory',
      ));
    }

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Added product "${product.name}" (SKU: ${product.sku})',
        entityType: ActivityEntityType.inventory,
        entityId: product.id,
        entityName: product.name,
        timestamp: DateTime.now(),
      ));
    }
  }

  Future<void> updateProduct(Product updated, {String? actorId, String? actorName}) async {
    if (updated.quantity < 0) {
      throw ArgumentError('Stock quantity cannot be negative.');
    }
    await _firestore
        .collection('products')
        .doc(updated.id)
        .update(updated.toFirestoreUpdate());

    if (updated.isLowStock) {
      await DataService.instance.addNotification(AppNotification(
        id: generateId(),
        title: '⚠️ Low Stock Alert',
        body: '${updated.name} is below minimum stock level (${updated.quantity} left)',
        type: NotificationType.lowStock,
        createdAt: DateTime.now(),
        targetUserId: '',
        relatedEntityId: updated.id,
        relatedEntityType: 'inventory',
      ));
    }

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Updated product "${updated.name}"',
        entityType: ActivityEntityType.inventory,
        entityId: updated.id,
        entityName: updated.name,
        timestamp: DateTime.now(),
      ));
    }
  }

  /// Atomically adjusts quantity by [delta] (+/-) inside a Firestore
  /// transaction so concurrent adjustments preserve exact stock and never go negative.
  Future<void> adjustQuantity(
    String productId,
    int delta, {
    String? actorId,
    String? actorName,
  }) async {
    final docRef = _firestore.collection('products').doc(productId);
    String productName = productId;
    int minStock = 0;

    final newQty = await _firestore.runTransaction<int>((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists || snap.data() == null) {
        throw StateError('Product not found.');
      }
      final data = snap.data()!;
      productName = (data['name'] as String?) ?? productId;
      minStock = (data['minStockLevel'] as num?)?.toInt() ?? 0;
      final currentQty = (data['quantity'] as num?)?.toInt() ?? 0;
      final updatedQty = currentQty + delta;
      if (updatedQty < 0) {
        throw StateError('Stock cannot go below 0.');
      }
      tx.update(docRef, {
        'quantity': updatedQty,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return updatedQty;
    });

    if (newQty <= minStock) {
      await DataService.instance.addNotification(AppNotification(
        id: generateId(),
        title: '⚠️ Low Stock Alert',
        body: '$productName is below minimum stock level ($newQty left)',
        type: NotificationType.lowStock,
        createdAt: DateTime.now(),
        targetUserId: '',
        relatedEntityId: productId,
        relatedEntityType: 'inventory',
      ));
    }

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Adjusted stock for "$productName" (${delta >= 0 ? '+$delta' : '$delta'} → $newQty)',
        entityType: ActivityEntityType.inventory,
        entityId: productId,
        entityName: productName,
        timestamp: DateTime.now(),
      ));
    }
  }

  Future<void> deleteProduct(String productId, {String? actorId, String? actorName}) async {
    final product = _products.where((p) => p.id == productId).firstOrNull;
    await _firestore.collection('products').doc(productId).delete();

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Deleted product "${product?.name ?? productId}"',
        entityType: ActivityEntityType.inventory,
        entityId: productId,
        entityName: product?.name ?? productId,
        timestamp: DateTime.now(),
      ));
    }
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
