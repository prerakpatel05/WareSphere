class Zone {
  final String id;
  final String name;
  final String code;
  final ZoneType type;
  final int capacity;
  final int currentOccupancy;
  final String description;
  final List<String> rackIds;
  final bool isActive;
  final DateTime createdAt;
  /// Timestamp of the last update — shown as "Last updated HH:MM"
  final DateTime? updatedAt;

  Zone({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    required this.capacity,
    this.currentOccupancy = 0,
    this.description = '',
    this.rackIds = const [],
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  double get occupancyPercentage =>
      capacity > 0 ? (currentOccupancy / capacity) * 100 : 0;
  bool get isNearCapacity => occupancyPercentage >= 80;
  bool get isAtCapacity => currentOccupancy >= capacity;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'code': code,
        'type': type.name,
        'capacity': capacity,
        'currentOccupancy': currentOccupancy,
        'description': description,
        'rackIds': rackIds,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  static Zone fromJson(Map<String, dynamic> json) => Zone(
        id: json['id'],
        name: json['name'],
        code: json['code'],
        type: ZoneType.values.firstWhere((t) => t.name == json['type']),
        capacity: json['capacity'],
        currentOccupancy: json['currentOccupancy'] ?? 0,
        description: json['description'] ?? '',
        rackIds: List<String>.from(json['rackIds'] ?? []),
        isActive: json['isActive'] ?? true,
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt:
            json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
      );

  Zone copyWith({
    String? id,
    String? name,
    String? code,
    ZoneType? type,
    int? capacity,
    int? currentOccupancy,
    String? description,
    List<String>? rackIds,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Zone(
        id: id ?? this.id,
        name: name ?? this.name,
        code: code ?? this.code,
        type: type ?? this.type,
        capacity: capacity ?? this.capacity,
        currentOccupancy: currentOccupancy ?? this.currentOccupancy,
        description: description ?? this.description,
        rackIds: rackIds ?? this.rackIds,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

enum ZoneType { receiving, storage, picking, shipping, quarantine, returns }