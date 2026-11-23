import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/antd_app_theme.dart';
import '../../models/visit.dart';
import '../../providers/store_provider.dart';
import '../../services/api_service.dart';

class AdminVisitGalleryScreen extends StatefulWidget {
  const AdminVisitGalleryScreen({super.key});

  @override
  State<AdminVisitGalleryScreen> createState() => _AdminVisitGalleryScreenState();
}

class _AdminVisitGalleryScreenState extends State<AdminVisitGalleryScreen> {
  final AntdInputController _searchController = AntdInputController();
  final ScrollController _scrollController = ScrollController();
  DateTime? _selectedDate;
  bool _onlyWithPhotos = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250) {
        _loadMoreVisits();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadVisits();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _loadVisits({bool forceRefresh = false}) {
    final dateStr = _selectedDate != null
        ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
        : null;

    context.read<StoreProvider>().loadVisits(
          search: _searchController.text.trim().isNotEmpty
              ? _searchController.text.trim()
              : null,
          date: dateStr,
          hasPhoto: _onlyWithPhotos ? true : null,
          forceRefresh: forceRefresh,
        );
  }

  void _loadMoreVisits() {
    final provider = context.read<StoreProvider>();
    if (provider.isVisitsLoading || provider.isLoadingMoreVisits || !provider.hasMoreVisits) return;

    final dateStr = _selectedDate != null
        ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
        : null;

    provider.loadMoreVisits(
      search: _searchController.text.trim().isNotEmpty
          ? _searchController.text.trim()
          : null,
      date: dateStr,
      hasPhoto: _onlyWithPhotos ? true : null,
    );
  }

  Future<void> _showServerConfigDialog() async {
    final apiService = ApiService();
    final urlController = AntdInputController()..text = apiService.baseUrl;
    try {
      await AntdDialog(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AntdIcon(icon: AntdIcons.set, style: AntdIconStyle(color: Colors.brown)),
            SizedBox(width: 8),
            Text('Server API & Media'),
          ],
        ),
        builder: (close, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Alamat server backend yang sedang digunakan untuk memuat API dan foto:',
                style: TextStyle(fontSize: 12, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              AntdInput(
                controller: urlController,
                placeholder: const Text('Base URL API'),
                style: AntdInputStyle(
                  bodyStyle: AntdBoxStyle(
                    color: Colors.grey.shade100,
                    radius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              AntdBox(
                style: AntdBoxStyle(
                  padding: const EdgeInsets.all(8),
                  color: Colors.amber.shade50,
                  radius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Text(
                  '💡 Panduan Koneksi Perangkat Fisik (HP):\n'
                  '• Wi-Fi LAN: http://<IP-Komputer>:8000/api\n'
                  '  (Jalankan: php artisan serve --host=0.0.0.0 --port=8000)\n'
                  '• Kabel USB (ADB): http://localhost:8000/api\n'
                  '  (Jalankan: adb reverse tcp:8000 tcp:8000)',
                  style: TextStyle(fontSize: 11, color: Colors.brown),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: AntdButton(
                      fill: AntdButtonFill.none,
                      onTap: () => close(),
                      child: const Text('Tutup'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AntdButton(
                      fill: AntdButtonFill.solid,
                      onTap: () async {
                        final url = urlController.text.trim();
                        await apiService.setBaseUrl(url);
                        if (mounted) {
                          close();
                          _loadVisits(forceRefresh: true);
                          AntdToast.show(
                            'Server URL diubah ke: $url',
                            position: AntdToastPosition.bottom,
                          );
                        }
                      },
                      child: const Text('Simpan & Refresh'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ).open<void>();
    } finally {
      urlController.dispose();
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
      helpText: 'Pilih Tanggal Kunjungan',
      confirmText: 'PILIH',
      cancelText: 'BATAL',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.brown.shade800,
              onPrimary: Colors.white,
              onSurface: Colors.brown.shade900,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadVisits(forceRefresh: true);
    }
  }

  void _clearDate() {
    setState(() => _selectedDate = null);
    _loadVisits(forceRefresh: true);
  }

  Future<void> _openLocationInMaps(double lat, double lng, String label) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        AntdToast.show(
          'Tidak dapat membuka Google Maps untuk koordinat ($lat, $lng)',
          position: AntdToastPosition.bottom,
        );
      }
    }
  }

  void _showPhotoDetailDialog(StoreVisit visit) {
    AntdDialog(
      type: AntdDialogType.normal,
      style: const AntdDialogStyle(
        bodyStyle: AntdBoxStyle(
          color: Colors.black,
          radius: BorderRadius.all(Radius.circular(20)),
          padding: EdgeInsets.zero,
          width: 0.9,
          layoutModes: [AntdBoxLayoutMode.factorWidth],
        ),
        contentStyle: AntdBoxStyle(padding: EdgeInsets.zero, alignment: Alignment.center),
      ),
      builder: (close, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with close button
          AntdBox(
            style: const AntdBoxStyle(
              color: Colors.black54,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    visit.storeName ?? 'Detail Foto Kunjungan',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                AntdIcon(
                  icon: AntdIcons.close,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => close(),
                ),
              ],
            ),
          ),

          // Interactive zoomable image
          Flexible(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: visit.resolvedPhotoUrl != null
                  ? Image.network(
                      visit.resolvedPhotoUrl!,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: AntdLoading(
                              circular: true,
                              style: AntdLoadingStyle(color: Colors.white),
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 250,
                        color: Colors.grey.shade900,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.broken_image_rounded, color: Colors.white54, size: 48),
                            const SizedBox(height: 8),
                            const Text(
                              'Gagal memuat gambar',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              visit.resolvedPhotoUrl ?? '',
                              style: const TextStyle(color: Colors.white38, fontSize: 10),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Container(
                      height: 250,
                      color: Colors.grey.shade900,
                      child: const Center(
                        child: Text(
                          'Tidak ada foto pada kunjungan ini',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    ),
            ),
          ),

          // Details at bottom
          AntdBox(
            style: const AntdBoxStyle(color: Colors.black, padding: EdgeInsets.all(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.storefront_rounded, color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        visit.storeName ?? 'Toko #${visit.storeId}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                if (visit.storeAddress != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on_outlined, color: Colors.white54, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          visit.storeAddress!,
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(color: Colors.white24, height: 16),
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      visit.salesName != null
                          ? 'Sales: ${visit.salesName}'
                          : 'Sales ID: ${visit.userId}',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const Spacer(),
                    const Icon(Icons.access_time_rounded, color: Colors.white54, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      visit.formattedDateTime,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
                if (visit.notes != null && visit.notes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AntdBox(
                    style: AntdBoxStyle(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      color: Colors.white.withValues(alpha: 0.08),
                      radius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Catatan: "${visit.notes}"',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontStyle: FontStyle.italic,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                if (visit.hasCoordinates) ...[
                  const SizedBox(height: 10),
                  AntdButton(
                    block: true,
                    fill: AntdButtonFill.outline,
                    icon: const AntdIcon(icon: AntdIcons.location),
                    style: const AntdButtonStyle(
                      buttonStyle: AntdBoxStyle(
                        radius: BorderRadius.all(Radius.circular(8)),
                        textStyle: TextStyle(color: Colors.amber, fontWeight: FontWeight.w600),
                        border: Border.fromBorderSide(BorderSide(color: Colors.amber)),
                      ),
                      iconStyle: AntdIconStyle(color: Colors.amber, size: 16),
                    ),
                    onTap: () {
                      _openLocationInMaps(
                        visit.latitude!,
                        visit.longitude!,
                        visit.storeName ?? 'Toko',
                      );
                    },
                    child: const Text('Buka Lokasi di Google Maps'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ).open<void>();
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
            backIcon: Navigator.of(context).canPop() ? const AntdIcon(icon: AntdIcons.left) : null,
            onBack: () => Navigator.of(context).maybePop(),
            title: const Text('Foto Kunjungan Sales'),
            subTitle: const Text('Monitoring dokumentasi foto check-in toko'),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (kDebugMode) ...[
                  AntdIcon(
                    icon: AntdIcons.set,
                    style: const AntdIconStyle(color: Colors.white),
                    onTap: _showServerConfigDialog,
                  ),
                  const SizedBox(width: 8),
                ],
                AntdIcon(
                  icon: AntdIcons.loop,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => _loadVisits(forceRefresh: true),
                ),
              ],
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
              subTitleStyle: AntdBoxStyle(
                textStyle: TextStyle(color: Colors.white70, fontSize: 11),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
              rightExpanded: false,
            ),
          ),

          // Filter & Search Header Card
          AntdBox(
            style: AntdBoxStyle(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              color: token.colorBgContainer,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search field
                AntdInput(
                  controller: _searchController,
                  placeholder: const Text('Cari nama toko, alamat, atau nama sales...'),
                  prefix: const AntdIcon(
                    icon: AntdIcons.search,
                    style: AntdIconStyle(color: BaccoColors.primary),
                  ),
                  onSubmitted: (_) => _loadVisits(forceRefresh: true),
                  onClear: () => _loadVisits(forceRefresh: true),
                  style: AntdInputStyle(
                    bodyStyle: AntdBoxStyle(
                      color: Colors.grey.shade100,
                      radius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    placeholderStyle: AntdBoxStyle(
                      textStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Date filter and photo toggle row
                Row(
                  children: [
                    // Date button
                    AntdBox(
                      onTap: _pickDate,
                      style: AntdBoxStyle(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        radius: BorderRadius.circular(8),
                        color: _selectedDate != null ? Colors.brown.shade50 : Colors.transparent,
                        border: Border.all(
                          color: _selectedDate != null ? Colors.brown.shade700 : Colors.grey.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AntdIcon(
                            icon: AntdIcons.calendar,
                            style: AntdIconStyle(
                              size: 15,
                              color: _selectedDate != null ? Colors.brown.shade800 : Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedDate != null
                                ? '${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}'
                                : 'Semua Tanggal',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _selectedDate != null ? Colors.brown.shade800 : Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_selectedDate != null) ...[
                      const SizedBox(width: 4),
                      AntdIcon(
                        icon: AntdIcons.closeCircle,
                        style: const AntdIconStyle(
                          size: 18,
                          color: Colors.redAccent,
                          bodyStyle: AntdBoxStyle(padding: EdgeInsets.all(4)),
                        ),
                        onTap: _clearDate,
                      ),
                    ],
                    const Spacer(),

                    // Only photo toggle tag
                    AntdTag(
                      color: AntdColor.primary,
                      fill: _onlyWithPhotos ? AntdTagFill.solid : AntdTagFill.outline,
                      onTap: () {
                        setState(() => _onlyWithPhotos = !_onlyWithPhotos);
                        _loadVisits(forceRefresh: true);
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AntdIcon(
                            icon: _onlyWithPhotos ? AntdIcons.picture : AntdIcons.pictures,
                            style: AntdIconStyle(
                              size: 14,
                              color: _onlyWithPhotos ? Colors.white : Colors.brown.shade800,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Ada Foto',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _onlyWithPhotos ? Colors.white : Colors.brown.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const AntdDivider(),

          // Visits List
          Expanded(
            child: Consumer<StoreProvider>(
              builder: (context, storeProvider, child) {
                if (storeProvider.isVisitsLoading && storeProvider.visits.isEmpty) {
                  return const Center(
                    child: AntdLoading(),
                  );
                }

                if (storeProvider.visitsErrorMessage != null && storeProvider.visits.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AntdIcon(
                            icon: AntdIcons.exclamationCircle,
                            style: AntdIconStyle(size: 56, color: Colors.red.shade400),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Gagal memuat foto kunjungan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            storeProvider.visitsErrorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                          const SizedBox(height: 16),
                          AntdButton(
                            icon: const AntdIcon(icon: AntdIcons.loop),
                            onTap: () => _loadVisits(forceRefresh: true),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final visits = storeProvider.visits;

                if (visits.isEmpty) {
                  return Center(
                    child: AntdEmpty(
                      image: Icon(
                        Icons.photo_library_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      description: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Belum ada riwayat foto kunjungan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Foto check-in sales akan muncul di sini secara real-time.',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: Colors.brown.shade800,
                  onRefresh: () async {
                    _loadVisits(forceRefresh: true);
                  },
                  child: ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    itemCount: visits.length + (storeProvider.isLoadingMoreVisits ? 1 : 0),
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == visits.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: AntdLoading(
                              circular: true,
                              size: 22,
                              color: AntdColor.primary,
                            ),
                          ),
                        );
                      }
                      final visit = visits[index];
                      return _buildVisitCard(visit);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisitCard(StoreVisit visit) {
    final token = AntdTheme.ofToken(context);
    final hasPhoto = visit.resolvedPhotoUrl != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AntdBox(
        style: AntdBoxStyle(
          color: token.colorBgContainer,
          radius: BorderRadius.circular(14),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        onTap: () => _showPhotoDetailDialog(visit),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top section: Store Name & Visit Date/Time Header
            AntdBox(
              style: AntdBoxStyle(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                color: Colors.brown.shade50,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AntdBox(
                    style: AntdBoxStyle(
                      padding: const EdgeInsets.all(7),
                      color: Colors.brown.shade800,
                      radius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.store_mall_directory_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visit.storeName ?? 'Toko #${visit.storeId}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C1810),
                          ),
                        ),
                        if (visit.storeAddress != null && visit.storeAddress!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              visit.storeAddress!,
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Date and Time Badge
                  AntdBox(
                    style: AntdBoxStyle(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      color: Colors.white,
                      border: Border.all(color: Colors.brown.shade200),
                      radius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_month_outlined, size: 12, color: Colors.brown.shade800),
                            const SizedBox(width: 4),
                            Text(
                              visit.formattedDate,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.brown.shade900,
                              ),
                            ),
                          ],
                        ),
                        if (visit.formattedTime.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.access_time_rounded, size: 11, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  visit.formattedTime,
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Middle section: Photo Preview (or placeholder banner)
            if (hasPhoto)
              Stack(
                children: [
                  Container(
                    height: 190,
                    width: double.infinity,
                    color: Colors.black12,
                    child: Image.network(
                      visit.resolvedPhotoUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 600,
                      cacheHeight: 400,
                      filterQuality: FilterQuality.low,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return Container(
                          color: Colors.grey.shade200,
                          child: const Center(
                            child: AntdLoading(
                              circular: true,
                              size: 22,
                              color: AntdColor.primary,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 140,
                        color: Colors.grey.shade200,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 36),
                              const SizedBox(height: 6),
                              const Text('Foto tidak dapat dimuat', style: TextStyle(color: Colors.grey, fontSize: 12)),
                              const SizedBox(height: 2),
                              Text(
                                visit.resolvedPhotoUrl ?? '',
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 9),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: AntdBox(
                      style: AntdBoxStyle(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        color: Colors.black.withValues(alpha: 0.65),
                        radius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.zoom_in_rounded, color: Colors.white, size: 15),
                          SizedBox(width: 4),
                          Text(
                            'Sentuh untuk Perbesar',
                            style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else
              AntdBox(
                style: AntdBoxStyle(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  color: Colors.grey.shade50,
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.no_photography_outlined, color: Colors.grey.shade400, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Kunjungan dicatat tanpa foto',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom section: Sales Person, Notes & GPS
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sales Rep row
                  Row(
                    children: [
                      const Icon(Icons.person_outline_rounded, size: 16, color: Colors.brown),
                      const SizedBox(width: 6),
                      Text(
                        'Dipotret oleh: ',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      Expanded(
                        child: Text(
                          visit.salesName ?? 'Sales #${visit.userId}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2C1810),
                          ),
                        ),
                      ),
                      if (visit.salesPhone != null && visit.salesPhone!.isNotEmpty)
                        Text(
                          visit.salesPhone!,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                    ],
                  ),

                  // Notes
                  if (visit.notes != null && visit.notes!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    AntdBox(
                      style: AntdBoxStyle(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        color: Colors.amber.shade50,
                        radius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.sticky_note_2_outlined, size: 14, color: Colors.amber.shade900),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              visit.notes!,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.brown.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // GPS Coordinates & Map Link
                  if (visit.hasCoordinates) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded, size: 14, color: Colors.red.shade700),
                        const SizedBox(width: 4),
                        Text(
                          '${visit.latitude!.toStringAsFixed(5)}, ${visit.longitude!.toStringAsFixed(5)}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                        const Spacer(),
                        AntdBox(
                          onTap: () => _openLocationInMaps(
                            visit.latitude!,
                            visit.longitude!,
                            visit.storeName ?? 'Toko',
                          ),
                          style: const AntdBoxStyle(
                            padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                          ),
                          child: Row(
                            children: [
                              Text(
                                'Buka Peta',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.brown.shade800,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.brown.shade800),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
