import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _parseOptionalDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class Product {
  final String id;
  final String name;
  final String sku;
  final String batchNumber;
  final int quantity;
  final int minStockLevel;
  final DateTime? expiryDate;
  final String zoneId;
  final String category;
  final double unitPrice;
  final String supplierId;
  final DateTime createdAt;
  /// Timestamp of the last quantity/detail update — shown in UI as "Last updated HH:MM"
  final DateTime? updatedAt;

  Product({
    required this.id,
    required this.name,
    required this.sku,
    required this.batchNumber,
    required this.quantity,
    required this.minStockLevel,
    this.expiryDate,
    required this.zoneId,
    required this.category,
    required this.unitPrice,
    required this.supplierId,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isLowStock => quantity <= minStockLevel;
  bool get isExpired => expiryDate != null && expiryDate!.isBefore(DateTime.now());
  bool get isExpiringSoon =>
      expiryDate != null && expiryDate!.difference(DateTime.now()).inDays <= 30;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sku': sku,
        'batchNumber': batchNumber,
        'quantity': quantity,
        'minStockLevel': minStockLevel,
        'expiryDate': expiryDate?.toIso8601String(),
        'zoneId': zoneId,
        'category': category,
        'unitPrice': unitPrice,
        'supplierId': supplierId,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  static Product fromJson(Map<String, dynamic> json) => Product(
        id: json['id'],
        name: json['name'],
        sku: json['sku'],
        batchNumber: json['batchNumber'],
        quantity: json['quantity'],
        minStockLevel: json['minStockLevel'],
        expiryDate:
            json['expiryDate'] != null ? DateTime.parse(json['expiryDate']) : null,
        zoneId: json['zoneId'],
        category: json['category'],
        unitPrice: (json['unitPrice'] as num).toDouble(),
        supplierId: json['supplierId'],
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt:
            json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
      );

  Map<String, dynamic> toFirestoreCreate() => {
        'id': id,
        'name': name,
        'sku': sku,
        'batchNumber': batchNumber,
        'quantity': quantity < 0 ? 0 : quantity,
        'minStockLevel': minStockLevel < 0 ? 0 : minStockLevel,
        'expiryDate': expiryDate != null ? Timestamp.fromDate(expiryDate!) : null,
        'zoneId': zoneId,
        'category': category,
        'unitPrice': unitPrice < 0 ? 0.0 : unitPrice,
        'supplierId': supplierId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toFirestoreUpdate() => {
        'name': name,
        'sku': sku,
        'batchNumber': batchNumber,
        'quantity': quantity < 0 ? 0 : quantity,
        'minStockLevel': minStockLevel < 0 ? 0 : minStockLevel,
        'expiryDate': expiryDate != null ? Timestamp.fromDate(expiryDate!) : null,
        'zoneId': zoneId,
        'category': category,
        'unitPrice': unitPrice < 0 ? 0.0 : unitPrice,
        'supplierId': supplierId,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Product fromFirestore(String docId, Map<String, dynamic> data) => Product(
        id: (data['id'] as String?) ?? docId,
        name: (data['name'] as String?) ?? '',
        sku: (data['sku'] as String?) ?? '',
        batchNumber: (data['batchNumber'] as String?) ?? '',
        quantity: ((data['quantity'] as num?)?.toInt() ?? 0).clamp(0, 99999999),
        minStockLevel: ((data['minStockLevel'] as num?)?.toInt() ?? 0).clamp(0, 99999999),
        expiryDate: _parseOptionalDateTime(data['expiryDate']),
        zoneId: (data['zoneId'] as String?) ?? '',
        category: (data['category'] as String?) ?? '',
        unitPrice: ((data['unitPrice'] as num?)?.toDouble() ?? 0.0).clamp(0.0, double.infinity),
        supplierId: (data['supplierId'] as String?) ?? '',
        createdAt: _parseOptionalDateTime(data['createdAt']) ?? DateTime.now(),
        updatedAt: _parseOptionalDateTime(data['updatedAt']),
      );

  Product copyWith({
    String? id,
    String? name,
    String? sku,
    String? batchNumber,
    int? quantity,
    int? minStockLevel,
    DateTime? expiryDate,
    String? zoneId,
    String? category,
    double? unitPrice,
    String? supplierId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Product(
        id: id ?? this.id,
        name: name ?? this.name,
        sku: sku ?? this.sku,
        batchNumber: batchNumber ?? this.batchNumber,
        quantity: quantity ?? this.quantity,
        minStockLevel: minStockLevel ?? this.minStockLevel,
        expiryDate: expiryDate ?? this.expiryDate,
        zoneId: zoneId ?? this.zoneId,
        category: category ?? this.category,
        unitPrice: unitPrice ?? this.unitPrice,
        supplierId: supplierId ?? this.supplierId,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}