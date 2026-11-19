import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../models/order.dart';
import '../../services/printer_service.dart';

class ReceiptScreen extends StatefulWidget {
  final Order order;
  final Map<String, dynamic> receiptData;

  const ReceiptScreen({
    super.key,
    required this.order,
    required this.receiptData,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final PrinterService _printerService = PrinterService();
  bool _isPrinting = false;

  String get _receiptText {
    final source = widget.receiptData['plain_text_58mm']?.toString() ?? '';
    final excludedLines = RegExp(
      r'^\s*(?:tunai\s*diterima|uang\s+(?:tunai\s+)?diterima|cash\s+(?:received|paid)|kembalian|change|tanda\s*(?:terima|tangan))\b|^\s*[\(\[]?\s*(?:\.{3,}|_{3,})\s*[\)\]]?\s*$',
      caseSensitive: false,
    );
    final body = source
        .split(RegExp(r'\r?\n'))
        .where((line) => !excludedLines.hasMatch(line))
        .join('\n')
        .trimRight();
    return body;
  }

  Future<void> _handlePrint() async {
    if (_isPrinting) return;
    setState(() => _isPrinting = true);

    try {
      if (!await _printerService.isConnected) {
        final devices = await _printerService.getAvailablePrinters();
        if (!mounted) return;

        final device = await showDialog<BluetoothInfo>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pilih Printer Bluetooth'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: devices.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final printer = devices[index];
                  return ListTile(
                    leading: const Icon(Icons.print_outlined),
                    title: Text(
                      printer.name.isEmpty ? 'Printer Bluetooth' : printer.name,
                    ),
                    subtitle: Text(printer.macAdress),
                    onTap: () => Navigator.pop(dialogContext, printer),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
            ],
          ),
        );
        if (!mounted || device == null) return;
        await _printerService.connectPrinter(device);
      }

      await _printerService.printReceipt(plainText58mm: _receiptText);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Struk berhasil dikirim ke ${_printerService.connectedDeviceName ?? 'printer Bluetooth'}.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _handleCopy() async {
    await _printerService.copyReceiptToClipboard(_receiptText);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teks struk berhasil disalin ke clipboard!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final plainText = _receiptText;
    final connectedPrinterName = _printerService.connectedDeviceName;

    return Scaffold(
      backgroundColor: const Color(0xFFF2EFE9),
      appBar: AppBar(
        title: const Text('Faktur Penjualan Kanvas (58mm)'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Salin Teks Struk',
            onPressed: _handleCopy,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // Thermal receipt preview at standard 58mm width.
            Container(
              width: 320,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Receipt Header Sawtooth simulation
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.receipt_outlined, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text(
                        'STRUK STANDAR 58MM',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Monospaced text matching standard 58mm printer output
                  SelectableText(
                    plainText,
                    style: const TextStyle(
                      fontFamily: 'Courier',
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text(
              connectedPrinterName == null
                  ? 'Belum terhubung ke printer'
                  : 'Terhubung: $connectedPrinterName',
              style: TextStyle(
                color: connectedPrinterName == null
                    ? Colors.grey.shade700
                    : Colors.green.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),

            SizedBox(
              width: 320,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.print),
                label: _isPrinting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        connectedPrinterName == null
                            ? 'PILIH PRINTER & CETAK'
                            : 'PRINT STRUK BLUETOOTH',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isPrinting ? null : _handlePrint,
              ),
            ),
            const SizedBox(height: 10),

            // Done Button
            SizedBox(
              width: 320,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Transaksi Selesai'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
