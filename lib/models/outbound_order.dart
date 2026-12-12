import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseOutboundDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalOutboundDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class OutboundOrder {
  final String id;
  final String customerName;
  final String customerContact;
  final String deliveryAddress;
  final String? vehicleId;
  final List<OutboundItem> items;
  final DateTime orderDate;
  final DateTime expectedDispatch;
  final DateTime? actualDispatch;
  final OutboundStatus status;
  final String? trackingNumber;
  final String? invoiceNumber;
  final String notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? createdByUserId;

  OutboundOrder({
    required this.id,
    required this.customerName,
    required this.customerContact,
    required this.deliveryAddress,
    this.vehicleId,
    required this.items,
    required this.orderDate,
    required this.expectedDispatch,
    this.actualDispatch,
    required this.status,
    this.trackingNumber,
    this.invoiceNumber,
    this.notes = '',
    required this.createdAt,
    this.updatedAt,
    this.createdByUserId,
  });

  double get totalValue =>
      items.fold(0.0, (total, item) => total + (item.quantity * item.unitPrice));
  int get totalItems => items.fold(0, (total, item) => total + item.quantity);
  bool get hasDeparted =>
      actualDispatch != null ||
      status == OutboundStatus.dispatched ||
      status == OutboundStatus.delivered;

  OutboundOrder copyWith({
    String? id,
    String? customerName,
    String? customerContact,
    String? deliveryAddress,
    String? vehicleId,
    List<OutboundItem>? items,
    DateTime? orderDate,
    DateTime? expectedDispatch,
    DateTime? actualDispatch,
    OutboundStatus? status,
    String? trackingNumber,
    String? invoiceNumber,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdByUserId,
  }) =>
      OutboundOrder(
        id: id ?? this.id,
        customerName: customerName ?? this.customerName,
        customerContact: customerContact ?? this.customerContact,
        deliveryAddress: deliveryAddress ?? this.deliveryAddress,
        vehicleId: vehicleId ?? this.vehicleId,
        items: items ?? this.items,
        orderDate: orderDate ?? this.orderDate,
        expectedDispatch: expectedDispatch ?? this.expectedDispatch,
        actualDispatch: actualDispatch ?? this.actualDispatch,
        status: status ?? this.status,
        trackingNumber: trackingNumber ?? this.trackingNumber,
        invoiceNumber: invoiceNumber ?? this.invoiceNumber,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        createdByUserId: createdByUserId ?? this.createdByUserId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerName': customerName,
        'customerContact': customerContact,
        'deliveryAddress': deliveryAddress,
        'vehicleId': vehicleId,
        'items': items.map((item) => item.toJson()).toList(),
        'orderDate': orderDate.toIso8601String(),
        'expectedDispatch': expectedDispatch.toIso8601String(),
        'actualDispatch': actualDispatch?.toIso8601String(),
        'status': status.name,
        'trackingNumber': trackingNumber,
        'invoiceNumber': invoiceNumber,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'createdByUserId': createdByUserId,
      };

  static OutboundOrder fromJson(Map<String, dynamic> json) => OutboundOrder(
        id: json['id'] as String,
        customerName: json['customerName'] as String,
        customerContact: (json['customerContact'] as String?) ?? '',
        deliveryAddress: (json['deliveryAddress'] as String?) ?? '',
        vehicleId: json['vehicleId'] as String?,
        items: (json['items'] as List<dynamic>? ?? [])
            .map((item) => OutboundItem.fromJson(item as Map<String, dynamic>))
            .toList(),
        orderDate: DateTime.parse(json['orderDate'] as String),
        expectedDispatch: DateTime.parse(json['expectedDispatch'] as String),
        actualDispatch: _parseOptionalOutboundDateTime(json['actualDispatch']),
        status: OutboundStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => OutboundStatus.pending,
        ),
        trackingNumber: json['trackingNumber'] as String?,
        invoiceNumber: json['invoiceNumber'] as String?,
        notes: (json['notes'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: _parseOptionalOutboundDateTime(json['updatedAt']),
        createdByUserId: json['createdByUserId'] as String?,
      );

  Map<String, dynamic> toFirestoreCreate({String? actorUid}) {
    final initialStatus = (status == OutboundStatus.picking || status == OutboundStatus.packed)
        ? status.name
        : OutboundStatus.pending.name;
    return {
      'id': id,
      'customerName': customerName.trim(),
      'customerContact': customerContact.trim(),
      'deliveryAddress': deliveryAddress.trim(),
      'vehicleId': vehicleId,
      'items': items.map((item) => item.toFirestore()).toList(),
      'orderDate': Timestamp.fromDate(orderDate),
      'expectedDispatch': Timestamp.fromDate(expectedDispatch),
      'actualDispatch': null,
      'status': initialStatus,
      if (trackingNumber != null && trackingNumber!.trim().isNotEmpty)
        'trackingNumber': trackingNumber!.trim(),
      if (invoiceNumber != null && invoiceNumber!.trim().isNotEmpty)
        'invoiceNumber': invoiceNumber!.trim(),
      'notes': notes.trim(),
      if (createdByUserId != null || actorUid != null)
        'createdByUserId': createdByUserId ?? actorUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static OutboundOrder fromFirestore(String docId, Map<String, dynamic> data) {
    final rawItems = data['items'] as List<dynamic>? ?? const [];
    final createdAt = _parseOutboundDateTime(data['createdAt']);
    return OutboundOrder(
      id: (data['id'] as String?) ?? docId,
      customerName: (data['customerName'] as String?) ?? '',
      customerContact: (data['customerContact'] as String?) ?? '',
      deliveryAddress: (data['deliveryAddress'] as String?) ?? '',
      vehicleId: data['vehicleId'] as String?,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OutboundItem.fromFirestore)
          .toList(),
      orderDate: _parseOutboundDateTime(data['orderDate'], fallback: createdAt),
      expectedDispatch: _parseOutboundDateTime(data['expectedDispatch'], fallback: createdAt),
      actualDispatch: _parseOptionalOutboundDateTime(data['actualDispatch']),
      status: OutboundStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => OutboundStatus.pending,
      ),
      trackingNumber: data['trackingNumber'] as String?,
      invoiceNumber: data['invoiceNumber'] as String?,
      notes: (data['notes'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt: _parseOptionalOutboundDateTime(data['updatedAt']),
      createdByUserId: data['createdByUserId'] as String?,
    );
  }
}

class OutboundItem {
  final String productId;
  final String productName;
  final String sku;
  final int quantity;
  final double unitPrice;
  final String fromZoneId;

  OutboundItem({
    required this.productId,
    required this.productName,
    required this.sku,
    required this.quantity,
    required this.unitPrice,
    required this.fromZoneId,
  });

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'sku': sku,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'fromZoneId': fromZoneId,
      };

  Map<String, dynamic> toFirestore() => toJson();

  static OutboundItem fromJson(Map<String, dynamic> json) => OutboundItem(
        productId: (json['productId'] as String?) ?? '',
        productName: (json['productName'] as String?) ?? '',
        sku: (json['sku'] as String?) ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 0,
        unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0.0,
        fromZoneId: (json['fromZoneId'] as String?) ?? '',
      );

  static OutboundItem fromFirestore(Map<String, dynamic> data) => fromJson(data);
}

enum OutboundStatus { pending, picking, packed, dispatched, delivered }
