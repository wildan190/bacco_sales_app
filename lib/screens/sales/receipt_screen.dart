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
    String source = widget.receiptData['plain_text_58mm']?.toString() ?? '';
    if (source.trim().isEmpty) {
      source = _build32ColText(widget.order, widget.receiptData);
    }

    final excludedLines = RegExp(
      r'^\s*(?:tunai\s*diterima|uang\s+(?:tunai\s+)?diterima|cash\s+(?:received|paid)|kembalian|change|tanda\s*(?:terima|tangan))\b|^\s*[\(\[]?\s*(?:\.{3,}|_{3,})\s*[\)\]]?\s*$',
      caseSensitive: false,
    );

    return source
        .split(RegExp(r'\r?\n'))
        .where((line) => !excludedLines.hasMatch(line))
        .join('\n')
        .trimRight();
  }

  String _build32ColText(Order order, Map<String, dynamic> data) {
    final storeName = order.storeName ?? data['header']?['store_name'] ?? 'TOKO';
    final storeAddress = order.storeAddress ?? data['header']?['store_address'] ?? '';
    final invoice = order.invoiceNumber.isNotEmpty ? order.invoiceNumber : (data['header']?['invoice_number'] ?? 'INV-OFFLINE');
    final dateStr = order.createdAt ?? data['header']?['date'] ?? DateTime.now().toString().substring(0, 16);
    final total = order.totalAmount > 0 ? order.totalAmount : (data['summary']?['total'] as num?)?.toDouble() ?? 0.0;

    const w = 32;
    final divider = '-' * w;
    final doubleDivider = '=' * w;

    String center(String text) {
      final t = text.trim();
      if (t.length >= w) return t.substring(0, w);
      final left = (w - t.length) ~/ 2;
      return ' ' * left + t;
    }

    String rowBetween(String left, String right) {
      final space = w - (left.length + right.length);
      if (space < 1) return '$left $right';
      return left + (' ' * space) + right;
    }

    final lines = <String>[];
    lines.add(center('BACCO DISTRIBUSI'));
    lines.add(center('Sales Kanvas'));
    lines.add(doubleDivider);
    lines.add('FAKTUR PENJUALAN KANVAS');
    lines.add('No.  : $invoice');
    lines.add('Tgl  : $dateStr');
    lines.add(divider);
    lines.add('PELANGGAN:');
    lines.add(storeName.length > 32 ? storeName.substring(0, 32) : storeName);
    if (storeAddress.isNotEmpty) {
      lines.add(storeAddress.length > 32 ? storeAddress.substring(0, 32) : storeAddress);
    }
    lines.add(divider);

    for (final item in order.items) {
      final name = item.productName.length > w ? item.productName.substring(0, w) : item.productName;
      lines.add(name);
      final qtyPrice = '${item.quantity}x${item.unitPrice.toInt()}';
      final subtotalStr = 'Rp ${item.subtotal.toInt()}';
      lines.add(rowBetween(qtyPrice, subtotalStr));
    }

    lines.add(divider);
    lines.add(rowBetween('TOTAL', 'Rp ${total.toInt()}'));
    lines.add(doubleDivider);
    lines.add(center('Barang diterima baik & lengkap'));
    lines.add('\n\n');

    return lines.join('\n');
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
        title: const Text('Faktur Penjualan (Mini 58mm/40mm)'),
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
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        child: Column(
          children: [
            // Thermal receipt preview at compact layout width (32 columns max).
            Center(
              child: Container(
                width: 280,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Receipt Header Sawtooth simulation
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_outlined, size: 14, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'STRUK MINI 32 KOLOM',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade600,
                              letterSpacing: 1.0,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Monospaced text matching 32-column mini thermal printer output
                    SelectableText(
                      plainText,
                      style: const TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 10.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              connectedPrinterName == null
                  ? 'Belum terhubung ke printer'
                  : 'Terhubung: $connectedPrinterName',
              style: TextStyle(
                fontSize: 12,
                color: connectedPrinterName == null
                    ? Colors.grey.shade700
                    : Colors.green.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),

            SizedBox(
              width: 280,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.print, size: 18),
                label: _isPrinting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        connectedPrinterName == null
                            ? 'PILIH PRINTER & CETAK'
                            : 'PRINT STRUK BLUETOOTH',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _isPrinting ? null : _handlePrint,
              ),
            ),
            const SizedBox(height: 10),

            // Done Button
            SizedBox(
              width: 280,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Transaksi Selesai', style: TextStyle(fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
