import 'package:bacco_sales_app/models/order.dart';
import 'package:bacco_sales_app/screens/sales/receipt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('receipt omits cash received, change, and receipt signature', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReceiptScreen(
          order: Order(
            id: 1,
            invoiceNumber: 'INV-1',
            userId: 1,
            storeId: 1,
            totalAmount: 100,
            cashPaid: 150,
            changeDue: 50,
          ),
          receiptData: {
            'plain_text_58mm': 'STRUK TOKO\nTunai diterima: Rp 150\nKembalian: Rp 50\nTanda Terima Toko\n(...........)\nTotal: Rp 100',
            'esc_pos_hex': '1B 40',
          },
        ),
      ),
    );

    final receipt = tester.widget<SelectableText>(find.byType(SelectableText));

    expect(receipt.data, contains('STRUK TOKO'));
    expect(receipt.data, contains('Total: Rp 100'));
    expect(receipt.data, isNot(contains('Tunai diterima')));
    expect(receipt.data, isNot(contains('Kembalian')));
    expect(receipt.data, isNot(contains('TANDA TERIMA TOKO')));
    expect(receipt.data, isNot(contains('...........')));
    expect(receipt.data, isNot(contains('(........................)')));
  });
}
