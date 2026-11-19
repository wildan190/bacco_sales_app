import 'package:bacco_sales_app/services/printer_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('groons.web.app/print');
  final printerService = PrinterService();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('hexToBytes parses whitespace-separated ESC/POS data', () {
    expect(printerService.hexToBytes('1B 40\n0A'), [0x1B, 0x40, 0x0A]);
  });

  test('hexToBytes rejects incomplete or malformed data', () {
    expect(
      () => printerService.hexToBytes('1B 4'),
      throwsA(isA<PrinterException>()),
    );
    expect(
      () => printerService.hexToBytes('1B ZZ'),
      throwsA(isA<PrinterException>()),
    );
  });

  test('printing does not report success when the printer is disconnected', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => false);

    await expectLater(
      printerService.printReceipt(plainText58mm: 'test'),
      throwsA(isA<PrinterException>()),
    );
  });
}
