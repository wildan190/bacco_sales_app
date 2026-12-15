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
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      productId: json['product_id'] is int
          ? json['product_id'] as int
          : int.tryParse(json['product_id']?.toString() ?? '0') ?? 0,
      productName: json['product_name'] ?? 'Produk',
      productSku: json['product_sku']?.toString(),
      quantity: json['quantity'] is int
          ? json['quantity'] as int
          : int.tryParse(json['quantity']?.toString() ?? '0') ?? 0,
      unitPrice: json['unit_price'] != null
          ? double.tryParse(json['unit_price'].toString()) ?? 0.0
          : 0.0,
      subtotal: json['subtotal'] != null
          ? double.tryParse(json['subtotal'].toString()) ?? 0.0
          : 0.0,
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
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      invoiceNumber: json['invoice_number']?.toString() ?? '',
      userId: json['user_id'] is int
          ? json['user_id'] as int
          : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      salesName: json['sales_name']?.toString(),
      storeId: json['store_id'] is int
          ? json['store_id'] as int
          : int.tryParse(json['store_id']?.toString() ?? '0') ?? 0,
      storeName: json['store_name']?.toString(),
      storeAddress: json['store_address']?.toString(),
      totalAmount: json['total_amount'] != null
          ? double.tryParse(json['total_amount'].toString()) ?? 0.0
          : 0.0,
      cashPaid: json['cash_paid'] != null
          ? double.tryParse(json['cash_paid'].toString()) ?? 0.0
          : 0.0,
      changeDue: json['change_due'] != null
          ? double.tryParse(json['change_due'].toString()) ?? 0.0
          : 0.0,
      paymentMethod: json['payment_method']?.toString() ?? 'cash',
      notes: json['notes']?.toString(),
      status: json['status']?.toString() ?? 'completed',
      createdAt: json['created_at']?.toString(),
      items: itemsList,
    );
  }
}
