import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../config/antd_app_theme.dart';
import '../../widgets/text_editing_controller_scope.dart';

class BarcodeScannerScreen extends StatefulWidget {
  final String title;
  final String? subtitle;

  const BarcodeScannerScreen({
    super.key,
    this.title = 'Scan Barcode Produk',
    this.subtitle = 'Arahkan kamera ke barcode produk tembakau/rokok',
  });

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  late final MobileScannerController _controller;
  bool _hasDetected = false;
  bool _isTorchOn = false;

  @override
  void initState() {
    super.initState();
    // Optimized CameraX configuration for high performance & instant autofocus
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      autoStart: true,
      returnImage: false, // Optimized: don't allocate image bitmaps, only scan string
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasDetected) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue ?? barcode.displayValue;
      if (code != null && code.trim().isNotEmpty) {
        setState(() => _hasDetected = true);
        Navigator.pop(context, code.trim());
        break;
      }
    }
  }

  Future<void> _showManualInputDialog() async {
    await AntdDialog(
      title: const Text('Input Barcode Manual'),
      type: AntdDialogType.confirm,
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const [''],
        builder: (ctx, controllers) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nomor Barcode / Serial',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              placeholder: const Text('Contoh: BAC1712345678'),
              prefix: const AntdIcon(icon: AntdIcons.scanCode),
              onChange: (val) => controllers[0].text = val ?? '',
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AntdButton(
                    fill: AntdButtonFill.none,
                    onTap: () => close(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AntdButton(
                    color: AntdColor.primary,
                    onTap: () {
                      final val = controllers[0].text.trim();
                      if (val.isNotEmpty) {
                        close();
                        Navigator.pop(context, val);
                      }
                    },
                    child: const Text('Gunakan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).open<void>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          AntdNavBar(
            safeArea: AntdPosition.top,
            onBack: () => Navigator.of(context).maybePop(),
            backIcon: const AntdIcon(icon: AntdIcons.left),
            title: Text(widget.title),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: Colors.black),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
            ),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AntdIcon(
                  onTap: () async {
                    await _controller.toggleTorch();
                    setState(() => _isTorchOn = !_isTorchOn);
                  },
                  child: Icon(
                    _isTorchOn ? Icons.flash_on : Icons.flash_off,
                    color: _isTorchOn ? BaccoColors.accent : Colors.white70,
                  ),
                ),
                const SizedBox(width: 8),
                AntdIcon(
                  onTap: () => _controller.switchCamera(),
                  child: const Icon(
                    Icons.flip_camera_android,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                // Live CameraX preview
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam_off_outlined,
                              color: Colors.redAccent,
                              size: 54,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Kamera tidak dapat diakses:\n${error.errorDetails?.message ?? error.toString()}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 20),
                            AntdButton(
                              icon: const Icon(Icons.keyboard),
                              onTap: _showManualInputDialog,
                              child: const Text('Input Kode Manual'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Viewfinder Scan Frame Overlay
                Center(
                  child: Container(
                    width: 270,
                    height: 270,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.amber, width: 2.5),
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.transparent,
                    ),
                    child: Stack(
                      children: [
                        // Corner accents
                        Align(
                          alignment: Alignment.center,
                          child: Container(
                            height: 2,
                            width: 240,
                            color: Colors.redAccent.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Subtitle / Instructional Guide
                Positioned(
                  top: 24,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.subtitle ?? 'Arahkan kamera ke barcode',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),

                // Bottom Action: Input Manual
                Positioned(
                  bottom: 36,
                  left: 40,
                  right: 40,
                  child: AntdButton(
                    block: true,
                    onTap: _showManualInputDialog,
                    icon: const Icon(Icons.keyboard, color: Colors.black87),
                    style: const AntdButtonStyle(
                      buttonStyle: AntdBoxStyle(
                        color: Colors.white,
                        radius: BorderRadius.all(Radius.circular(12)),
                        padding: EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                    child: const Text(
                      'Ketik Barcode Manual',
                      style: TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
