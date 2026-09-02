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
  // Assigned order ids for simple planning without backend
  final List<String> assignedOutboundOrderIds;
  final List<String> assignedInboundOrderIds;
  // Current load in generic units (sum of assigned goods units)
  final int currentLoadUnits;
  final DateTime createdAt;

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
  };

  static Vehicle fromJson(Map<String, dynamic> json) => Vehicle(
    id: json['id'],
    name: json['name'],
    registrationNumber: json['registrationNumber'],
    type: VehicleType.values.firstWhere((t) => t.name == json['type']),
    status: VehicleStatus.values.firstWhere((s) => s.name == json['status']),
    capacity: (json['capacity'] as num).toDouble(),
    assignedDriverId: json['assignedDriverId'],
    lastMaintenance: DateTime.parse(json['lastMaintenance']),
    nextMaintenanceDue: DateTime.parse(json['nextMaintenanceDue']),
    fuelLevel: (json['fuelLevel'] as num?)?.toDouble() ?? 100.0,
    notes: json['notes'] ?? '',
    assignedOutboundOrderIds: List<String>.from(json['assignedOutboundOrderIds'] ?? const []),
    assignedInboundOrderIds: List<String>.from(json['assignedInboundOrderIds'] ?? const []),
    currentLoadUnits: json['currentLoadUnits'] ?? 0,
    createdAt: DateTime.parse(json['createdAt']),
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
  }) => Vehicle(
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
  );
}

enum VehicleType { forklift, truck, van, dolly, crane }
enum VehicleStatus { available, inUse, maintenance, outOfService }