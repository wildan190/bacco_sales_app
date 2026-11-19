class OrderItem {
  final int id;
  final int productId;
  final String productName;
  final String? productSku;
  final int quantity;
  final double unitPrice;
  final double subtotal;

  OrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    this.productSku,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      productId: json['product_id'] is int ? json['product_id'] : int.parse(json['product_id'].toString()),
      productName: json['product_name'] ?? 'Produk',
      productSku: json['product_sku'],
      quantity: json['quantity'] is int ? json['quantity'] : int.parse(json['quantity'].toString()),
      unitPrice: json['unit_price'] != null ? double.parse(json['unit_price'].toString()) : 0.0,
      subtotal: json['subtotal'] != null ? double.parse(json['subtotal'].toString()) : 0.0,
    );
  }
}

class Order {
  final int id;
  final String invoiceNumber;
  final int userId;
  final String? salesName;
  final int storeId;
  final String? storeName;
  final String? storeAddress;
  final double totalAmount;
  final double cashPaid;
  final double changeDue;
  final String paymentMethod;
  final String? notes;
  final String status;
  final String? createdAt;
  final List<OrderItem> items;

  Order({
    required this.id,
    required this.invoiceNumber,
    required this.userId,
    this.salesName,
    required this.storeId,
    this.storeName,
    this.storeAddress,
    required this.totalAmount,
    required this.cashPaid,
    required this.changeDue,
    this.paymentMethod = 'cash',
    this.notes,
    this.status = 'completed',
    this.createdAt,
    this.items = const [],
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    var itemsList = <OrderItem>[];
    if (json['items'] is List) {
      itemsList = (json['items'] as List)
          .map((i) => OrderItem.fromJson(i as Map<String, dynamic>))
          .toList();
    }

    return Order(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      invoiceNumber: json['invoice_number'] ?? '',
      userId: json['user_id'] is int ? json['user_id'] : int.parse(json['user_id'].toString()),
      salesName: json['sales_name'],
      storeId: json['store_id'] is int ? json['store_id'] : int.parse(json['store_id'].toString()),
      storeName: json['store_name'],
      storeAddress: json['store_address'],
      totalAmount: json['total_amount'] != null ? double.parse(json['total_amount'].toString()) : 0.0,
      cashPaid: json['cash_paid'] != null ? double.parse(json['cash_paid'].toString()) : 0.0,
      changeDue: json['change_due'] != null ? double.parse(json['change_due'].toString()) : 0.0,
      paymentMethod: json['payment_method'] ?? 'cash',
      notes: json['notes'],
      status: json['status'] ?? 'completed',
      createdAt: json['created_at'],
      items: itemsList,
    );
  }
}
