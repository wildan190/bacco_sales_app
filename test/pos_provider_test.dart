import 'package:flutter_test/flutter_test.dart';
import 'package:bacco_sales_app/models/product.dart';
import 'package:bacco_sales_app/providers/pos_provider.dart';

void main() {
  test('checkout rejects a cart without a selected store', () async {
    final provider = PosProvider();
    provider.addToCart(
      Product(id: 1, name: 'Test product', sku: 'TEST-1', price: 100, stock: 5),
    );
    provider.setCashPaid(100);

    expect(await provider.checkout(), isNull);
    expect(provider.errorMessage, contains('pilih toko'));
  });
}
