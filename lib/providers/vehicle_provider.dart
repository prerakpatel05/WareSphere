import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the vehicles collection in Firestore for active admins.
class VehicleProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  VehicleProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<Vehicle> _vehicles = [];
  bool _isLoading = false;
  String? _error;

  String? _boundUserId;
  UserRole? _boundRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _vehiclesSub;
  bool _isDisposed = false;

  List<Vehicle> get vehicles => _vehicles;
  bool get isLoading => _isLoading;
  String? get error => _error;

  int get availableCount =>
      _vehicles.where((v) => v.status == VehicleStatus.available).length;
  int get inUseCount =>
      _vehicles.where((v) => v.status == VehicleStatus.inUse).length;

  Vehicle? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    return vehicles.where((v) => v.id == id).firstOrNull;
  }

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null || user.role != UserRole.admin) {
      if (_boundUserId == null && _vehiclesSub == null && _vehicles.isEmpty) {
        return;
      }
      _vehiclesSub?.cancel();
      _vehiclesSub = null;
      _boundUserId = null;
      _boundRole = null;
      _vehicles = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && _boundRole == user.role && _vehiclesSub != null) {
      return;
    }

    _vehiclesSub?.cancel();
    _boundUserId = user.id;
    _boundRole = user.role;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _vehiclesSub = _firestore.collection('vehicles').snapshots().listen(
      (snap) {
        if (_isDisposed || _boundUserId != user.id) return;
        _vehicles = snap.docs
            .map((doc) => Vehicle.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUserId != user.id) return;
        _isLoading = false;
        _error = 'Failed to stream vehicles.';
        notifyListeners();
      },
    );
  }

  Future<void> loadVehicles() async {
    if (_isDisposed || _boundUserId == null || _boundRole != UserRole.admin) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('vehicles').get();
      if (_isDisposed) return;
      _vehicles = snap.docs
          .map((doc) => Vehicle.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _error = null;
    } catch (_) {
      _error = 'Failed to load vehicles.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addVehicle(Vehicle vehicle, {String? actorId, String? actorName}) async {
    await _firestore
        .collection('vehicles')
        .doc(vehicle.id)
        .set(vehicle.toFirestoreCreate());
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Added vehicle "${vehicle.name}" (${vehicle.registrationNumber})',
        entityType: ActivityEntityType.vehicle,
        entityId: vehicle.id,
        entityName: vehicle.name,
        timestamp: DateTime.now(),
      ));
    }
  }

  Future<void> updateVehicle(Vehicle updated, {String? actorId, String? actorName}) async {
    await _firestore
        .collection('vehicles')
        .doc(updated.id)
        .update(updated.toFirestoreUpdate());
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Updated vehicle "${updated.name}"',
        entityType: ActivityEntityType.vehicle,
        entityId: updated.id,
        entityName: updated.name,
        timestamp: DateTime.now(),
      ));
    }
  }

  /// Atomically updates vehicle order assignments and keeps each pre-arrival /
  /// pre-departure order's [vehicleId] link consistent.
  Future<void> saveOrderAssignments({
    required Vehicle vehicle,
    required List<String> outboundOrderIds,
    required List<String> inboundOrderIds,
    required int currentLoadUnits,
    String? actorId,
    String? actorName,
  }) async {
    final vehicleRef = _firestore.collection('vehicles').doc(vehicle.id);
    final nextStatus = (outboundOrderIds.isNotEmpty || inboundOrderIds.isNotEmpty)
        ? VehicleStatus.inUse
        : VehicleStatus.available;

    await _firestore.runTransaction((tx) async {
      final vehSnap = await tx.get(vehicleRef);
      if (!vehSnap.exists) {
        throw StateError('Vehicle not found.');
      }

      final outSnaps = <DocumentReference<Map<String, dynamic>>,
          DocumentSnapshot<Map<String, dynamic>>>{};
      for (final oid in outboundOrderIds) {
        final ref = _firestore.collection('outbound_orders').doc(oid);
        outSnaps[ref] = await tx.get(ref);
      }

      final inSnaps = <DocumentReference<Map<String, dynamic>>,
          DocumentSnapshot<Map<String, dynamic>>>{};
      for (final iid in inboundOrderIds) {
        final ref = _firestore.collection('inbound_orders').doc(iid);
        inSnaps[ref] = await tx.get(ref);
      }

      tx.update(vehicleRef, {
        'assignedOutboundOrderIds': outboundOrderIds,
        'assignedInboundOrderIds': inboundOrderIds,
        'currentLoadUnits': currentLoadUnits < 0 ? 0 : currentLoadUnits,
        'status': nextStatus.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (final entry in outSnaps.entries) {
        final data = entry.value.data();
        if (entry.value.exists &&
            data != null &&
            data['actualDispatch'] == null &&
            data['status'] != 'dispatched' &&
            data['status'] != 'delivered' &&
            data['vehicleId'] != vehicle.id) {
          tx.update(entry.key, {
            'vehicleId': vehicle.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      for (final entry in inSnaps.entries) {
        final data = entry.value.data();
        if (entry.value.exists &&
            data != null &&
            data['actualArrival'] == null &&
            data['status'] != 'received' &&
            data['status'] != 'processed' &&
            data['vehicleId'] != vehicle.id) {
          tx.update(entry.key, {
            'vehicleId': vehicle.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    });

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Updated order assignments on vehicle "${vehicle.name}"',
        entityType: ActivityEntityType.vehicle,
        entityId: vehicle.id,
        entityName: vehicle.name,
        timestamp: DateTime.now(),
      ));
    }
  }

  Future<void> deleteVehicle(String vehicleId, {String? actorId, String? actorName}) async {
    final vehicle = findById(vehicleId);
    await _firestore.collection('vehicles').doc(vehicleId).delete();
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Deleted vehicle "${vehicle?.name ?? vehicleId}"',
        entityType: ActivityEntityType.vehicle,
        entityId: vehicleId,
        entityName: vehicle?.name ?? vehicleId,
        timestamp: DateTime.now(),
      ));
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _vehiclesSub?.cancel();
    _vehiclesSub = null;
    super.dispose();
  }
}
