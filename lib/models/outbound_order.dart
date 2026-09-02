class OutboundOrder {
  final String id;
  final String customerName;
  final String customerContact;
  final String deliveryAddress;
  final List<OutboundItem> items;
  final DateTime orderDate;
  final DateTime expectedDispatch;
  final DateTime? actualDispatch;
  final OutboundStatus status;
  final String? trackingNumber;
  final String? invoiceNumber;
  final String notes;
  final DateTime createdAt;

  OutboundOrder({
    required this.id,
    required this.customerName,
    required this.customerContact,
    required this.deliveryAddress,
    required this.items,
    required this.orderDate,
    required this.expectedDispatch,
    this.actualDispatch,
    required this.status,
    this.trackingNumber,
    this.invoiceNumber,
    this.notes = '',
    required this.createdAt,
  });

  double get totalValue => items.fold(0.0, (sum, item) => sum + (item.quantity * item.unitPrice));
  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'customerContact': customerContact,
    'deliveryAddress': deliveryAddress,
    'items': items.map((item) => item.toJson()).toList(),
    'orderDate': orderDate.toIso8601String(),
    'expectedDispatch': expectedDispatch.toIso8601String(),
    'actualDispatch': actualDispatch?.toIso8601String(),
    'status': status.name,
    'trackingNumber': trackingNumber,
    'invoiceNumber': invoiceNumber,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  static OutboundOrder fromJson(Map<String, dynamic> json) => OutboundOrder(
    id: json['id'],
    customerName: json['customerName'],
    customerContact: json['customerContact'],
    deliveryAddress: json['deliveryAddress'],
    items: (json['items'] as List).map((item) => OutboundItem.fromJson(item)).toList(),
    orderDate: DateTime.parse(json['orderDate']),
    expectedDispatch: DateTime.parse(json['expectedDispatch']),
    actualDispatch: json['actualDispatch'] != null ? DateTime.parse(json['actualDispatch']) : null,
    status: OutboundStatus.values.firstWhere((s) => s.name == json['status']),
    trackingNumber: json['trackingNumber'],
    invoiceNumber: json['invoiceNumber'],
    notes: json['notes'] ?? '',
    createdAt: DateTime.parse(json['createdAt']),
  );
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

  static OutboundItem fromJson(Map<String, dynamic> json) => OutboundItem(
    productId: json['productId'],
    productName: json['productName'],
    sku: json['sku'],
    quantity: json['quantity'],
    unitPrice: json['unitPrice'].toDouble(),
    fromZoneId: json['fromZoneId'],
  );
}

enum OutboundStatus { pending, picking, packed, dispatched, delivered }