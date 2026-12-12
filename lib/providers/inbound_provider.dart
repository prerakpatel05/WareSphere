import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages Firestore inbound orders and atomic vehicle-linked arrival recording.
class InboundProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  InboundProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<InboundOrder> _orders = [];
  bool _isLoading = false;
  String? _error;

  String? _boundUserId;
  UserRole? _boundRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSub;
  bool _isDisposed = false;

  List<InboundOrder> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null || user.role != UserRole.admin) {
      if (_boundUserId == null && _ordersSub == null && _orders.isEmpty) {
        return;
      }
      _ordersSub?.cancel();
      _ordersSub = null;
      _boundUserId = null;
      _boundRole = null;
      _orders = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && _boundRole == user.role && _ordersSub != null) {
      return;
    }

    _ordersSub?.cancel();
    _boundUserId = user.id;
    _boundRole = user.role;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _ordersSub = _firestore.collection('inbound_orders').snapshots().listen(
      (snap) {
        if (_isDisposed || _boundUserId != user.id) return;
        _orders = snap.docs
            .map((doc) => InboundOrder.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUserId != user.id) return;
        _isLoading = false;
        _error = 'Failed to stream inbound orders.';
        notifyListeners();
      },
    );
  }

  Future<void> loadOrders() async {
    if (_isDisposed || _boundUserId == null || _boundRole != UserRole.admin) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('inbound_orders').get();
      if (_isDisposed) return;
      _orders = snap.docs
          .map((doc) => InboundOrder.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _error = null;
    } catch (_) {
      _error = 'Failed to load inbound orders.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Creates an inbound order in Firestore linked to an existing vehicle.
  Future<void> createOrder(
    InboundOrder order, {
    String? actorId,
    String? actorName,
  }) async {
    final vehicleId = order.vehicleId?.trim() ?? '';
    if (vehicleId.isEmpty) {
      throw ArgumentError('A linked vehicle is required for an inbound order.');
    }

    final orderRef = _firestore.collection('inbound_orders').doc(order.id);
    final vehicleRef = _firestore.collection('vehicles').doc(vehicleId);

    await _firestore.runTransaction((tx) async {
      final vehicleSnap = await tx.get(vehicleRef);
      if (!vehicleSnap.exists) {
        throw StateError('Linked vehicle not found.');
      }

      tx.set(
        orderRef,
        order.toFirestoreCreate(actorUid: actorId ?? _boundUserId),
      );
      tx.update(vehicleRef, {
        'assignedInboundOrderIds': FieldValue.arrayUnion([order.id]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Created inbound order from "${order.supplierName}"',
        entityType: ActivityEntityType.vehicle,
        entityId: order.id,
        entityName: order.supplierName,
        timestamp: DateTime.now(),
      ));
    }
  }

  /// Records arrival for [orderId] using a server timestamp while validating
  /// the linked vehicle reference and preventing duplicate arrivals.
  /// Inventory product quantities remain unchanged.
  Future<void> recordArrival(
    String orderId, {
    String? actorId,
    String? actorName,
  }) async {
    final orderRef = _firestore.collection('inbound_orders').doc(orderId);
    String supplierName = orderId;

    await _firestore.runTransaction((tx) async {
      final orderSnap = await tx.get(orderRef);
      final data = orderSnap.data();
      if (!orderSnap.exists || data == null) {
        throw StateError('Inbound order not found.');
      }

      supplierName = (data['supplierName'] as String?) ?? orderId;
      final existingStatus = data['status'] as String?;
      if (data['actualArrival'] != null ||
          existingStatus == InboundStatus.received.name ||
          existingStatus == InboundStatus.processed.name) {
        throw StateError('Arrival has already been recorded for this order.');
      }

      final vehicleId = (data['vehicleId'] as String?)?.trim() ?? '';
      if (vehicleId.isEmpty) {
        throw StateError('Inbound order is not linked to a vehicle.');
      }

      final vehicleSnap = await tx.get(_firestore.collection('vehicles').doc(vehicleId));
      if (!vehicleSnap.exists) {
        throw StateError('Linked vehicle not found.');
      }

      tx.update(orderRef, {
        'status': InboundStatus.received.name,
        'actualArrival': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Recorded inbound arrival for "$supplierName"',
        entityType: ActivityEntityType.vehicle,
        entityId: orderId,
        entityName: supplierName,
        timestamp: DateTime.now(),
      ));
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _ordersSub?.cancel();
    _ordersSub = null;
    super.dispose();
  }
}
