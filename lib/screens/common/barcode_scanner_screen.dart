import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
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
    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const [''],
        builder: (ctx, controllers) => AlertDialog(
          title: const Text('Input Barcode Manual'),
          content: TextField(
            controller: controllers[0],
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nomor Barcode / Serial',
              hintText: 'Contoh: BAC1712345678',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final val = controllers[0].text.trim();
                if (val.isNotEmpty) {
                  Navigator.pop(ctx);
                  Navigator.pop(context, val);
                }
              },
              child: const Text('Gunakan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(
              _isTorchOn ? Icons.flash_on : Icons.flash_off,
              color: _isTorchOn ? Colors.amber : Colors.white70,
            ),
            tooltip: 'Senter',
            onPressed: () async {
              await _controller.toggleTorch();
              setState(() => _isTorchOn = !_isTorchOn);
            },
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_android, color: Colors.white70),
            tooltip: 'Ganti Kamera',
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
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
                      const Icon(Icons.videocam_off_outlined, color: Colors.redAccent, size: 54),
                      const SizedBox(height: 16),
                      Text(
                        'Kamera tidak dapat diakses:\n${error.errorDetails?.message ?? error.toString()}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.keyboard),
                        label: const Text('Input Kode Manual'),
                        onPressed: _showManualInputDialog,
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
            child: ElevatedButton.icon(
              icon: const Icon(Icons.keyboard),
              label: const Text('Ketik Barcode Manual'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.9),
                foregroundColor: Colors.black87,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _showManualInputDialog,
            ),
          ),
        ],
      ),
    );
  }
}
