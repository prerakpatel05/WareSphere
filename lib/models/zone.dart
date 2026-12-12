import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waresphere/models/product.dart';

DateTime? _parseOptionalZoneDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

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

  /// Calculates live occupancy from the distinct SKUs assigned to this zone.
  /// Reused by both admin and worker Zones screens.
  ZoneOccupancy computeOccupancy(Iterable<Product> products) {
    final skuKeys = <String>{};
    for (final product in products) {
      if (product.zoneId != id) continue;
      final normalizedSku = product.sku.trim().toUpperCase();
      skuKeys.add(
        normalizedSku.isNotEmpty ? 'sku:$normalizedSku' : 'id:${product.id}',
      );
    }
    return ZoneOccupancy(distinctSkus: skuKeys.length, capacity: capacity);
  }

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

  Map<String, dynamic> toFirestoreCreate() => {
        'id': id,
        'name': name,
        'code': code,
        'type': type.name,
        'capacity': capacity < 1 ? 1 : capacity,
        'currentOccupancy': currentOccupancy < 0 ? 0 : currentOccupancy,
        'description': description,
        'rackIds': rackIds,
        'isActive': isActive,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toFirestoreUpdate() => {
        'name': name,
        'code': code,
        'type': type.name,
        'capacity': capacity < 1 ? 1 : capacity,
        'currentOccupancy': currentOccupancy < 0 ? 0 : currentOccupancy,
        'description': description,
        'rackIds': rackIds,
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Zone fromFirestore(String docId, Map<String, dynamic> data) => Zone(
        id: (data['id'] as String?) ?? docId,
        name: (data['name'] as String?) ?? '',
        code: (data['code'] as String?) ?? '',
        type: ZoneType.values.firstWhere(
          (t) => t.name == data['type'],
          orElse: () => ZoneType.storage,
        ),
        capacity: ((data['capacity'] as num?)?.toInt() ?? 1).clamp(1, 99999999),
        currentOccupancy: ((data['currentOccupancy'] as num?)?.toInt() ?? 0).clamp(0, 99999999),
        description: (data['description'] as String?) ?? '',
        rackIds: (data['rackIds'] as List<dynamic>? ?? []).whereType<String>().toList(),
        isActive: data['isActive'] is bool ? data['isActive'] as bool : true,
        createdAt: _parseOptionalZoneDateTime(data['createdAt']) ?? DateTime.now(),
        updatedAt: _parseOptionalZoneDateTime(data['updatedAt']),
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

enum ZoneOccupancyStatus { normal, nearCapacity, atOrOverCapacity }

/// Live distinct-SKU occupancy metrics for a [Zone].
class ZoneOccupancy {
  final int distinctSkus;
  final int capacity;

  const ZoneOccupancy({
    required this.distinctSkus,
    required this.capacity,
  });

  /// Unclamped percentage (e.g., 110.0 for 11 distinct SKUs in capacity 10).
  double get percentage => capacity > 0 ? (distinctSkus * 100) / capacity : 0.0;

  /// Progress bar fraction clamped to [0.0, 1.0].
  double get barValue =>
      capacity > 0 ? (distinctSkus / capacity).clamp(0.0, 1.0) : 0.0;

  bool get isAtCapacity =>
      capacity > 0 ? distinctSkus >= capacity : distinctSkus > 0;

  bool get isNearCapacity => !isAtCapacity && percentage >= 80;

  ZoneOccupancyStatus get status {
    if (isAtCapacity) return ZoneOccupancyStatus.atOrOverCapacity;
    if (isNearCapacity) return ZoneOccupancyStatus.nearCapacity;
    return ZoneOccupancyStatus.normal;
  }

  String get counterLabel => '$distinctSkus/$capacity product types';
  String get percentageLabel => '${percentage.toStringAsFixed(0)}% full';
}