import 'package:flutter/foundation.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the vehicles (logistics) state.
class VehicleProvider extends ChangeNotifier {
  List<Vehicle> _vehicles = [];
  bool _isLoading = false;
  String? _error;

  List<Vehicle> get vehicles => _vehicles;
  bool get isLoading => _isLoading;
  String? get error => _error;

  int get availableCount =>
      _vehicles.where((v) => v.status == VehicleStatus.available).length;
  int get inUseCount =>
      _vehicles.where((v) => v.status == VehicleStatus.inUse).length;

  Future<void> loadVehicles() async {
    _isLoading = true;
    notifyListeners();
    try {
      _vehicles = await DataService.instance.getVehicles();
      _error = null;
    } catch (e) {
      _error = 'Failed to load vehicles.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addVehicle(Vehicle vehicle, {String? actorId, String? actorName}) async {
    await DataService.instance.addVehicle(vehicle);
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
    await loadVehicles();
  }

  Future<void> updateVehicle(Vehicle updated, {String? actorId, String? actorName}) async {
    await DataService.instance.updateVehicle(updated);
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
    await loadVehicles();
  }

  Future<void> deleteVehicle(String vehicleId, {String? actorId, String? actorName}) async {
    final vehicle = _vehicles.firstWhere((v) => v.id == vehicleId);
    await DataService.instance.deleteVehicle(vehicleId);
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Deleted vehicle "${vehicle.name}"',
        entityType: ActivityEntityType.vehicle,
        entityId: vehicleId,
        entityName: vehicle.name,
        timestamp: DateTime.now(),
      ));
    }
    await loadVehicles();
  }
}
