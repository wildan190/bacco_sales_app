import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../config/antd_app_theme.dart';
import '../../models/store.dart';
import '../../providers/store_provider.dart';

class VisitFormScreen extends StatefulWidget {
  final Store store;

  const VisitFormScreen({super.key, required this.store});

  @override
  State<VisitFormScreen> createState() => _VisitFormScreenState();
}

class _VisitFormScreenState extends State<VisitFormScreen> {
  final _notesController = AntdInputController();
  final _picker = ImagePicker();

  File? _imageFile;
  bool _isSubmitting = false;
  double? _visitLat;
  double? _visitLng;

  @override
  void initState() {
    super.initState();
    _visitLat = widget.store.latitude;
    _visitLng = widget.store.longitude;
    _fetchGpsLocation();
  }

  Future<void> _fetchGpsLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 4));
      if (mounted) {
        setState(() {
          _visitLat = pos.latitude;
          _visitLng = pos.longitude;
        });
      }
    } catch (_) {
      // Fallback to store coordinates
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (picked != null) {
        setState(() {
          _imageFile = File(picked.path);
        });
      }
    } catch (e) {
      if (mounted) {
        AntdToast.show(
          'Gagal mengambil gambar: $e',
          position: AntdToastPosition.bottom,
          toast: const AntdToast(type: AntdToastType.fail),
        );
      }
    }
  }

  Future<void> _submitVisit() async {
    setState(() => _isSubmitting = true);

    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final visit = await storeProvider.recordStoreVisit(
      storeId: widget.store.id,
      photoFile: _imageFile,
      notes: _notesController.text.trim(),
      latitude: _visitLat,
      longitude: _visitLng,
    );

    setState(() => _isSubmitting = false);

    if (visit != null && mounted) {
      AntdToast.show(
        'Kunjungan ke ${widget.store.name} berhasil dicatat!',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.success),
      );
      Navigator.pop(context);
    } else if (mounted) {
      AntdToast.show(
        storeProvider.errorMessage ?? 'Gagal menyimpan kunjungan.',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
  }

  Widget _buildNoStorePhotoBanner() {
    return Container(
      height: 180,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.brown.shade800, Colors.brown.shade900],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AntdBox(
            style: AntdBoxStyle(
              color: Colors.white.withValues(alpha: 0.15),
              radius: 26.radius.all,
              size: 52,
              alignment: Alignment.center,
            ),
            child: const Icon(Icons.storefront_rounded, size: 30, color: Colors.amber),
          ),
          const SizedBox(height: 10),
          Text(
            widget.store.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            widget.store.address,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);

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
            title: Text('Check-In: ${widget.store.name}'),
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
            ),
          ),
          // ── FOTO REFERENSI TOKO (Gantikan Google Map) ────────────────────
          if (widget.store.photoUrl != null)
            SizedBox(
              height: 220,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.store.photoUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    filterQuality: FilterQuality.low,
                    loadingBuilder: (ctx, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: Colors.brown.shade50,
                        child: const Center(
                          child: AntdLoading(),
                        ),
                      );
                    },
                    errorBuilder: (ctx, obj, e) => _buildNoStorePhotoBanner(),
                  ),
                  // Gradient scrim overlay
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.45),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.85),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                  // Top badge: Foto Referensi Toko
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.storefront_rounded, size: 14, color: Colors.amber),
                          SizedBox(width: 6),
                          Text(
                            'Foto Referensi Toko',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Bottom title: Store Name & Address
                  Positioned(
                    bottom: 12,
                    left: 14,
                    right: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.store.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 19,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.location_on, size: 13, color: Colors.white70),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                widget.store.address,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            _buildNoStorePhotoBanner(),

          // ── SCROLLABLE FORM (Check-In Camera & Notes) ─────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Store Info Card (Owner & Phone)
                  if (widget.store.ownerName != null || widget.store.phone != null)
                    AntdBox(
                      style: AntdBoxStyle(
                        color: token.colorBgContainer,
                        radius: 12.radius.all,
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: Border.all(color: Colors.grey.shade200),
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const AntdIcon(
                            icon: AntdIcons.user,
                            style: AntdIconStyle(size: 18, color: Colors.brown),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pemilik: ${widget.store.ownerName ?? "-"}'
                              '${widget.store.phone != null ? " • Telp: ${widget.store.phone}" : ""}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Photo Preview & Camera Check-in Picker
                  const Text(
                    'Foto Kunjungan Toko *',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 190,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: _imageFile != null
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(_imageFile!, fit: BoxFit.cover),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: AntdBox(
                                  style: AntdBoxStyle(
                                    color: Colors.black54,
                                    radius: 20.radius.all,
                                    size: 36,
                                    alignment: Alignment.center,
                                  ),
                                  child: AntdIcon(
                                    icon: AntdIcons.close,
                                    style: const AntdIconStyle(color: Colors.white),
                                    onTap: () => setState(() => _imageFile = null),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const AntdIcon(
                                  icon: AntdIcons.camera,
                                  style: AntdIconStyle(size: 40, color: Colors.black38),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Ambil foto toko / display produk langsung',
                                  style: TextStyle(color: Colors.black54, fontSize: 13),
                                ),
                                const SizedBox(height: 10),
                                AntdButton(
                                  icon: const AntdIcon(icon: AntdIcons.camera),
                                  onTap: () => _pickImage(ImageSource.camera),
                                  child: const Text('Buka Kamera Langsung'),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '* Wajib foto langsung di tempat via kamera (galeri dinonaktifkan)',
                                  style: TextStyle(color: Colors.red.shade700, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),

                  // Notes Field
                  const Text(
                    'Catatan Kunjungan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  AntdTextArea(
                    controller: _notesController,
                    maxLines: 3,
                    showCount: false,
                    placeholder: const Text('Contoh: Stok tembakau menipis, pemilik minta katalog promo...'),
                    style: AntdInputStyle(
                      bodyStyle: AntdBoxStyle(
                        color: token.colorBgContainer,
                        radius: 12.radius.all,
                        border: Border.all(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Submit Button
                  AntdButton(
                    block: true,
                    loading: _isSubmitting,
                    onTap: _isSubmitting ? null : _submitVisit,
                    child: const Text(
                      'SIMPAN KUNJUNGAN',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
