import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../config/antd_app_theme.dart';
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

        final device = await AntdActionSheet.show<BluetoothInfo>(
          devices
              .map(
                (printer) => AntdSheetAction(
                  title: Text(
                    printer.name.isEmpty ? 'Printer Bluetooth' : printer.name,
                  ),
                  description: Text(printer.macAdress),
                  onTap: (close) => close(printer),
                ),
              )
              .toList(),
          cancelText: const Text('Batal'),
          dismissOnAction: false,
          extra: const Text('Pilih Printer Bluetooth'),
        );
        if (!mounted || device == null) return;
        await _printerService.connectPrinter(device);
      }

      await _printerService.printReceipt(plainText58mm: _receiptText);

      if (mounted) {
        AntdToast.show(
          'Struk berhasil dikirim ke ${_printerService.connectedDeviceName ?? 'printer Bluetooth'}.',
          position: AntdToastPosition.bottom,
        );
      }
    } catch (error) {
      if (mounted) {
        AntdToast.show(
          error.toString(),
          position: AntdToastPosition.bottom,
        );
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _handleCopy() async {
    await _printerService.copyReceiptToClipboard(_receiptText);
    if (mounted) {
      AntdToast.show(
        'Teks struk berhasil disalin ke clipboard!',
        position: AntdToastPosition.bottom,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final plainText = _receiptText;
    final connectedPrinterName = _printerService.connectedDeviceName;

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          AntdNavBar(
            safeArea: AntdPosition.top,
            backIcon: Navigator.of(context).canPop()
                ? const AntdIcon(icon: AntdIcons.left)
                : null,
            onBack: () => Navigator.of(context).maybePop(),
            title: const Text('Faktur Penjualan Kanvas (58mm)'),
            right: Tooltip(
              message: 'Salin Teks Struk',
              child: AntdIcon(
                icon: Icons.copy,
                style: const AntdIconStyle(color: Colors.white),
                onTap: _handleCopy,
              ),
            ),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
              rightExpanded: false,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  // Thermal receipt preview at standard 58mm width.
                  AntdBox(
                    style: AntdBoxStyle(
                      width: 320,
                      padding: const EdgeInsets.all(18),
                      color: Colors.white,
                      radius: BorderRadius.circular(6),
                      shadows: [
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
                            AntdIcon(
                              icon: AntdIcons.receipt,
                              style: AntdIconStyle(color: Colors.grey.shade600),
                            ),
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
                    child: AntdButton(
                      block: true,
                      color: AntdColor.primary,
                      loading: _isPrinting,
                      icon: const AntdIcon(icon: Icons.print),
                      onTap: _handlePrint,
                      child: Text(
                        connectedPrinterName == null
                            ? 'PILIH PRINTER & CETAK'
                            : 'PRINT STRUK BLUETOOTH',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Done Button
                  SizedBox(
                    width: 320,
                    child: AntdButton(
                      fill: AntdButtonFill.outline,
                      onTap: () {
                        Navigator.pop(context);
                      },
                      child: const Text('Transaksi Selesai'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
