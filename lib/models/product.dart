class ProductBarcode {
  final int id;
  final int productId;
  final String barcode;
  final String status;

  ProductBarcode({
    required this.id,
    required this.productId,
    required this.barcode,
    required this.status,
  });

  factory ProductBarcode.fromJson(Map<String, dynamic> json) {
    return ProductBarcode(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      productId: json['product_id'] is int ? json['product_id'] : int.parse(json['product_id'].toString()),
      barcode: json['barcode'] ?? '',
      status: json['status'] ?? 'available',
    );
  }
}

class Product {
  final int id;
  final String name;
  final String sku;
  final String? description;
  final double price;
  final int stock;
  final bool isActive;
  final List<ProductBarcode> barcodes;

  Product({
    required this.id,
    required this.name,
    required this.sku,
    this.description,
    required this.price,
    required this.stock,
    this.isActive = true,
    this.barcodes = const [],
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    var barcodeList = <ProductBarcode>[];
    if (json['barcodes'] is List) {
      barcodeList = (json['barcodes'] as List)
          .map((item) => ProductBarcode.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    return Product(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      name: json['name'] ?? '',
      sku: json['sku'] ?? '',
      description: json['description'],
      price: json['price'] != null ? double.parse(json['price'].toString()) : 0.0,
      stock: json['stock'] is int ? json['stock'] : int.tryParse(json['stock'].toString()) ?? 0,
      isActive: json['is_active'] == true || json['is_active'] == 1,
      barcodes: barcodeList,
    );
  }
}
