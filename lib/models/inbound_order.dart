import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseInboundDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalInboundDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class InboundOrder {
  final String id;
  final String supplierName;
  final String supplierContact;
  final String? vehicleId;
  final List<InboundItem> items;
  final DateTime expectedArrival;
  final DateTime? actualArrival;
  final InboundStatus status;
  final String? grnNumber;
  final String notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? createdByUserId;

  InboundOrder({
    required this.id,
    required this.supplierName,
    required this.supplierContact,
    this.vehicleId,
    required this.items,
    required this.expectedArrival,
    this.actualArrival,
    required this.status,
    this.grnNumber,
    this.notes = '',
    required this.createdAt,
    this.updatedAt,
    this.createdByUserId,
  });

  double get totalValue => items.fold(0.0, (total, item) => total + (item.quantity * item.unitPrice));
  int get totalItems => items.fold(0, (total, item) => total + item.quantity);
  bool get hasArrived =>
      actualArrival != null ||
      status == InboundStatus.received ||
      status == InboundStatus.processed;

  InboundOrder copyWith({
    String? id,
    String? supplierName,
    String? supplierContact,
    String? vehicleId,
    List<InboundItem>? items,
    DateTime? expectedArrival,
    DateTime? actualArrival,
    InboundStatus? status,
    String? grnNumber,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdByUserId,
  }) =>
      InboundOrder(
        id: id ?? this.id,
        supplierName: supplierName ?? this.supplierName,
        supplierContact: supplierContact ?? this.supplierContact,
        vehicleId: vehicleId ?? this.vehicleId,
        items: items ?? this.items,
        expectedArrival: expectedArrival ?? this.expectedArrival,
        actualArrival: actualArrival ?? this.actualArrival,
        status: status ?? this.status,
        grnNumber: grnNumber ?? this.grnNumber,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        createdByUserId: createdByUserId ?? this.createdByUserId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'supplierName': supplierName,
        'supplierContact': supplierContact,
        'vehicleId': vehicleId,
        'items': items.map((item) => item.toJson()).toList(),
        'expectedArrival': expectedArrival.toIso8601String(),
        'actualArrival': actualArrival?.toIso8601String(),
        'status': status.name,
        'grnNumber': grnNumber,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'createdByUserId': createdByUserId,
      };

  static InboundOrder fromJson(Map<String, dynamic> json) => InboundOrder(
        id: json['id'] as String,
        supplierName: json['supplierName'] as String,
        supplierContact: (json['supplierContact'] as String?) ?? '',
        vehicleId: json['vehicleId'] as String?,
        items: (json['items'] as List<dynamic>? ?? [])
            .map((item) => InboundItem.fromJson(item as Map<String, dynamic>))
            .toList(),
        expectedArrival: DateTime.parse(json['expectedArrival'] as String),
        actualArrival: _parseOptionalInboundDateTime(json['actualArrival']),
        status: InboundStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => InboundStatus.pending,
        ),
        grnNumber: json['grnNumber'] as String?,
        notes: (json['notes'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: _parseOptionalInboundDateTime(json['updatedAt']),
        createdByUserId: json['createdByUserId'] as String?,
      );

  Map<String, dynamic> toFirestoreCreate({String? actorUid}) => {
        'id': id,
        'supplierName': supplierName.trim(),
        'supplierContact': supplierContact.trim(),
        'vehicleId': vehicleId,
        'items': items.map((item) => item.toFirestore()).toList(),
        'expectedArrival': Timestamp.fromDate(expectedArrival),
        'actualArrival': null,
        'status': status == InboundStatus.inTransit
            ? InboundStatus.inTransit.name
            : InboundStatus.pending.name,
        if (grnNumber != null && grnNumber!.trim().isNotEmpty)
          'grnNumber': grnNumber!.trim(),
        'notes': notes.trim(),
        if (createdByUserId != null || actorUid != null)
          'createdByUserId': createdByUserId ?? actorUid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static InboundOrder fromFirestore(String docId, Map<String, dynamic> data) {
    final rawItems = data['items'] as List<dynamic>? ?? const [];
    return InboundOrder(
      id: (data['id'] as String?) ?? docId,
      supplierName: (data['supplierName'] as String?) ?? '',
      supplierContact: (data['supplierContact'] as String?) ?? '',
      vehicleId: data['vehicleId'] as String?,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(InboundItem.fromFirestore)
          .toList(),
      expectedArrival: _parseInboundDateTime(data['expectedArrival']),
      actualArrival: _parseOptionalInboundDateTime(data['actualArrival']),
      status: InboundStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => InboundStatus.pending,
      ),
      grnNumber: data['grnNumber'] as String?,
      notes: (data['notes'] as String?) ?? '',
      createdAt: _parseInboundDateTime(data['createdAt']),
      updatedAt: _parseOptionalInboundDateTime(data['updatedAt']),
      createdByUserId: data['createdByUserId'] as String?,
    );
  }
}

class InboundItem {
  final String productId;
  final String productName;
  final String sku;
  final int quantity;
  final double unitPrice;
  final String batchNumber;
  final DateTime? expiryDate;
  final String assignedZoneId;

  InboundItem({
    required this.productId,
    required this.productName,
    required this.sku,
    required this.quantity,
    required this.unitPrice,
    required this.batchNumber,
    this.expiryDate,
    required this.assignedZoneId,
  });

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'sku': sku,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'batchNumber': batchNumber,
        'expiryDate': expiryDate?.toIso8601String(),
        'assignedZoneId': assignedZoneId,
      };

  Map<String, dynamic> toFirestore() => {
        'productId': productId,
        'productName': productName,
        'sku': sku,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'batchNumber': batchNumber,
        if (expiryDate != null) 'expiryDate': Timestamp.fromDate(expiryDate!),
        'assignedZoneId': assignedZoneId,
      };

  static InboundItem fromJson(Map<String, dynamic> json) => InboundItem(
        productId: (json['productId'] as String?) ?? '',
        productName: (json['productName'] as String?) ?? '',
        sku: (json['sku'] as String?) ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 0,
        unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0.0,
        batchNumber: (json['batchNumber'] as String?) ?? '',
        expiryDate: _parseOptionalInboundDateTime(json['expiryDate']),
        assignedZoneId: (json['assignedZoneId'] as String?) ?? '',
      );

  static InboundItem fromFirestore(Map<String, dynamic> data) => fromJson(data);
}

enum InboundStatus { pending, inTransit, received, processed }
