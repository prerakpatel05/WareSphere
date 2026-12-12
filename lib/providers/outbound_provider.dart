import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages Firestore outbound dispatch orders and atomic vehicle-linked departure recording.
class OutboundProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  OutboundProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<OutboundOrder> _orders = [];
  bool _isLoading = false;
  String? _error;

  String? _boundUserId;
  UserRole? _boundRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSub;
  bool _isDisposed = false;

  List<OutboundOrder> get orders => _orders;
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

    _ordersSub = _firestore.collection('outbound_orders').snapshots().listen(
      (snap) {
        if (_isDisposed || _boundUserId != user.id) return;
        _orders = snap.docs
            .map((doc) => OutboundOrder.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUserId != user.id) return;
        _isLoading = false;
        _error = 'Failed to stream outbound orders.';
        notifyListeners();
      },
    );
  }

  Future<void> loadOrders() async {
    if (_isDisposed || _boundUserId == null || _boundRole != UserRole.admin) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('outbound_orders').get();
      if (_isDisposed) return;
      _orders = snap.docs
          .map((doc) => OutboundOrder.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _error = null;
    } catch (_) {
      _error = 'Failed to load outbound orders.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Creates an outbound order linked to an existing vehicle inside a Firestore
  /// transaction so the order and vehicle link stay consistent.
  Future<void> createOrder(
    OutboundOrder order, {
    String? actorId,
    String? actorName,
  }) async {
    final vehicleId = order.vehicleId?.trim() ?? '';
    if (vehicleId.isEmpty) {
      throw ArgumentError('A linked vehicle is required for an outbound order.');
    }

    final orderRef = _firestore.collection('outbound_orders').doc(order.id);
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
        'assignedOutboundOrderIds': FieldValue.arrayUnion([order.id]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Created outbound order for "${order.customerName}"',
        entityType: ActivityEntityType.vehicle,
        entityId: order.id,
        entityName: order.customerName,
        timestamp: DateTime.now(),
      ));
    }
  }

  /// Records departure once for [orderId] using a server timestamp inside a
  /// Firestore transaction, validating the linked vehicle and leaving inventory
  /// quantities unchanged.
  Future<void> recordDeparture(
    String orderId, {
    String? actorId,
    String? actorName,
  }) async {
    final orderRef = _firestore.collection('outbound_orders').doc(orderId);
    String customerName = orderId;

    await _firestore.runTransaction((tx) async {
      final orderSnap = await tx.get(orderRef);
      final data = orderSnap.data();
      if (!orderSnap.exists || data == null) {
        throw StateError('Outbound order not found.');
      }

      customerName = (data['customerName'] as String?) ?? orderId;
      final existingStatus = data['status'] as String?;
      if (data['actualDispatch'] != null ||
          existingStatus == OutboundStatus.dispatched.name ||
          existingStatus == OutboundStatus.delivered.name) {
        throw StateError('Departure has already been recorded for this order.');
      }

      final vehicleId = (data['vehicleId'] as String?)?.trim() ?? '';
      if (vehicleId.isEmpty) {
        throw StateError('Outbound order is not linked to a vehicle.');
      }

      final vehicleRef = _firestore.collection('vehicles').doc(vehicleId);
      final vehicleSnap = await tx.get(vehicleRef);
      if (!vehicleSnap.exists) {
        throw StateError('Linked vehicle not found.');
      }

      tx.update(orderRef, {
        'status': OutboundStatus.dispatched.name,
        'actualDispatch': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(vehicleRef, {
        'assignedOutboundOrderIds': FieldValue.arrayUnion([orderId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Recorded outbound departure for "$customerName"',
        entityType: ActivityEntityType.vehicle,
        entityId: orderId,
        entityName: customerName,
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
