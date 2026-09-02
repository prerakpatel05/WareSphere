class InboundOrder {
  final String id;
  final String supplierName;
  final String supplierContact;
  final List<InboundItem> items;
  final DateTime expectedArrival;
  final DateTime? actualArrival;
  final InboundStatus status;
  final String? grnNumber;
  final String notes;
  final DateTime createdAt;

  InboundOrder({
    required this.id,
    required this.supplierName,
    required this.supplierContact,
    required this.items,
    required this.expectedArrival,
    this.actualArrival,
    required this.status,
    this.grnNumber,
    this.notes = '',
    required this.createdAt,
  });

  double get totalValue => items.fold(0.0, (sum, item) => sum + (item.quantity * item.unitPrice));
  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);

  Map<String, dynamic> toJson() => {
    'id': id,
    'supplierName': supplierName,
    'supplierContact': supplierContact,
    'items': items.map((item) => item.toJson()).toList(),
    'expectedArrival': expectedArrival.toIso8601String(),
    'actualArrival': actualArrival?.toIso8601String(),
    'status': status.name,
    'grnNumber': grnNumber,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
  };

  static InboundOrder fromJson(Map<String, dynamic> json) => InboundOrder(
    id: json['id'],
    supplierName: json['supplierName'],
    supplierContact: json['supplierContact'],
    items: (json['items'] as List).map((item) => InboundItem.fromJson(item)).toList(),
    expectedArrival: DateTime.parse(json['expectedArrival']),
    actualArrival: json['actualArrival'] != null ? DateTime.parse(json['actualArrival']) : null,
    status: InboundStatus.values.firstWhere((s) => s.name == json['status']),
    grnNumber: json['grnNumber'],
    notes: json['notes'] ?? '',
    createdAt: DateTime.parse(json['createdAt']),
  );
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

  static InboundItem fromJson(Map<String, dynamic> json) => InboundItem(
    productId: json['productId'],
    productName: json['productName'],
    sku: json['sku'],
    quantity: json['quantity'],
    unitPrice: json['unitPrice'].toDouble(),
    batchNumber: json['batchNumber'],
    expiryDate: json['expiryDate'] != null ? DateTime.parse(json['expiryDate']) : null,
    assignedZoneId: json['assignedZoneId'],
  );
}

enum InboundStatus { pending, inTransit, received, processed }