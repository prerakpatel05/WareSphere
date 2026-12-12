import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseVehicleDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalVehicleDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class Vehicle {
  final String id;
  final String name;
  final String registrationNumber;
  final VehicleType type;
  final VehicleStatus status;
  // Capacity is treated as generic load units (e.g., kg or boxes) depending on your warehouse policy.
  final double capacity;
  final String? assignedDriverId;
  final DateTime lastMaintenance;
  final DateTime nextMaintenanceDue;
  final double fuelLevel;
  final String notes;
  // Assigned order ids
  final List<String> assignedOutboundOrderIds;
  final List<String> assignedInboundOrderIds;
  // Current load in generic units (sum of assigned goods units)
  final int currentLoadUnits;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Vehicle({
    required this.id,
    required this.name,
    required this.registrationNumber,
    required this.type,
    this.status = VehicleStatus.available,
    required this.capacity,
    this.assignedDriverId,
    required this.lastMaintenance,
    required this.nextMaintenanceDue,
    this.fuelLevel = 100.0,
    this.notes = '',
    this.assignedOutboundOrderIds = const [],
    this.assignedInboundOrderIds = const [],
    this.currentLoadUnits = 0,
    required this.createdAt,
    this.updatedAt,
  });

  bool get needsMaintenance => DateTime.now().isAfter(nextMaintenanceDue);
  bool get isMaintenanceDue => DateTime.now().difference(nextMaintenanceDue).inDays >= -7;
  bool get isLowFuel => fuelLevel <= 25.0;
  double get loadPercentage => capacity == 0 ? 0 : (currentLoadUnits / capacity).clamp(0, 1);
  bool get isOverCapacity => currentLoadUnits > capacity;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'registrationNumber': registrationNumber,
        'type': type.name,
        'status': status.name,
        'capacity': capacity,
        'assignedDriverId': assignedDriverId,
        'lastMaintenance': lastMaintenance.toIso8601String(),
        'nextMaintenanceDue': nextMaintenanceDue.toIso8601String(),
        'fuelLevel': fuelLevel,
        'notes': notes,
        'assignedOutboundOrderIds': assignedOutboundOrderIds,
        'assignedInboundOrderIds': assignedInboundOrderIds,
        'currentLoadUnits': currentLoadUnits,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  static Vehicle fromJson(Map<String, dynamic> json) => Vehicle(
        id: json['id'] as String,
        name: json['name'] as String,
        registrationNumber: json['registrationNumber'] as String,
        type: VehicleType.values.firstWhere((t) => t.name == json['type']),
        status: VehicleStatus.values.firstWhere((s) => s.name == json['status']),
        capacity: (json['capacity'] as num).toDouble(),
        assignedDriverId: json['assignedDriverId'] as String?,
        lastMaintenance: DateTime.parse(json['lastMaintenance'] as String),
        nextMaintenanceDue: DateTime.parse(json['nextMaintenanceDue'] as String),
        fuelLevel: (json['fuelLevel'] as num?)?.toDouble() ?? 100.0,
        notes: (json['notes'] as String?) ?? '',
        assignedOutboundOrderIds: List<String>.from(json['assignedOutboundOrderIds'] ?? const []),
        assignedInboundOrderIds: List<String>.from(json['assignedInboundOrderIds'] ?? const []),
        currentLoadUnits: (json['currentLoadUnits'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: _parseOptionalVehicleDateTime(json['updatedAt']),
      );

  Map<String, dynamic> toFirestoreCreate() => {
        'id': id,
        'name': name.trim(),
        'registrationNumber': registrationNumber.trim(),
        'type': type.name,
        'status': status.name,
        'capacity': capacity,
        if (assignedDriverId != null && assignedDriverId!.isNotEmpty)
          'assignedDriverId': assignedDriverId,
        'lastMaintenance': Timestamp.fromDate(lastMaintenance),
        'nextMaintenanceDue': Timestamp.fromDate(nextMaintenanceDue),
        'fuelLevel': fuelLevel,
        'notes': notes.trim(),
        'assignedOutboundOrderIds': assignedOutboundOrderIds,
        'assignedInboundOrderIds': assignedInboundOrderIds,
        'currentLoadUnits': currentLoadUnits < 0 ? 0 : currentLoadUnits,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toFirestoreUpdate() => {
        'name': name.trim(),
        'registrationNumber': registrationNumber.trim(),
        'type': type.name,
        'status': status.name,
        'capacity': capacity,
        'assignedDriverId': assignedDriverId,
        'lastMaintenance': Timestamp.fromDate(lastMaintenance),
        'nextMaintenanceDue': Timestamp.fromDate(nextMaintenanceDue),
        'fuelLevel': fuelLevel,
        'notes': notes.trim(),
        'assignedOutboundOrderIds': assignedOutboundOrderIds,
        'assignedInboundOrderIds': assignedInboundOrderIds,
        'currentLoadUnits': currentLoadUnits < 0 ? 0 : currentLoadUnits,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Vehicle fromFirestore(String docId, Map<String, dynamic> data) => Vehicle(
        id: (data['id'] as String?) ?? docId,
        name: (data['name'] as String?) ?? '',
        registrationNumber: (data['registrationNumber'] as String?) ?? '',
        type: VehicleType.values.firstWhere(
          (t) => t.name == data['type'],
          orElse: () => VehicleType.truck,
        ),
        status: VehicleStatus.values.firstWhere(
          (s) => s.name == data['status'],
          orElse: () => VehicleStatus.available,
        ),
        capacity: (data['capacity'] as num?)?.toDouble() ?? 1.0,
        assignedDriverId: data['assignedDriverId'] as String?,
        lastMaintenance: _parseVehicleDateTime(data['lastMaintenance']),
        nextMaintenanceDue: _parseVehicleDateTime(data['nextMaintenanceDue']),
        fuelLevel: (data['fuelLevel'] as num?)?.toDouble() ?? 100.0,
        notes: (data['notes'] as String?) ?? '',
        assignedOutboundOrderIds:
            (data['assignedOutboundOrderIds'] as List<dynamic>? ?? [])
                .whereType<String>()
                .toList(),
        assignedInboundOrderIds:
            (data['assignedInboundOrderIds'] as List<dynamic>? ?? [])
                .whereType<String>()
                .toList(),
        currentLoadUnits: (data['currentLoadUnits'] as num?)?.toInt() ?? 0,
        createdAt: _parseVehicleDateTime(data['createdAt']),
        updatedAt: _parseOptionalVehicleDateTime(data['updatedAt']),
      );

  Vehicle copyWith({
    String? id,
    String? name,
    String? registrationNumber,
    VehicleType? type,
    VehicleStatus? status,
    double? capacity,
    String? assignedDriverId,
    DateTime? lastMaintenance,
    DateTime? nextMaintenanceDue,
    double? fuelLevel,
    String? notes,
    List<String>? assignedOutboundOrderIds,
    List<String>? assignedInboundOrderIds,
    int? currentLoadUnits,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Vehicle(
        id: id ?? this.id,
        name: name ?? this.name,
        registrationNumber: registrationNumber ?? this.registrationNumber,
        type: type ?? this.type,
        status: status ?? this.status,
        capacity: capacity ?? this.capacity,
        assignedDriverId: assignedDriverId ?? this.assignedDriverId,
        lastMaintenance: lastMaintenance ?? this.lastMaintenance,
        nextMaintenanceDue: nextMaintenanceDue ?? this.nextMaintenanceDue,
        fuelLevel: fuelLevel ?? this.fuelLevel,
        notes: notes ?? this.notes,
        assignedOutboundOrderIds: assignedOutboundOrderIds ?? this.assignedOutboundOrderIds,
        assignedInboundOrderIds: assignedInboundOrderIds ?? this.assignedInboundOrderIds,
        currentLoadUnits: currentLoadUnits ?? this.currentLoadUnits,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

enum VehicleType { forklift, truck, van, dolly, crane }
enum VehicleStatus { available, inUse, maintenance, outOfService }
