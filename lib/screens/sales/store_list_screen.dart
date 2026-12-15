import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/store.dart';
import '../../models/visit_schedule.dart';
import '../../providers/pos_provider.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/store_provider.dart';
import '../common/map_location_picker_screen.dart';
import 'pos_screen.dart';
import 'route_navigation_screen.dart';
import 'visit_form_screen.dart';

const BorderRadius _storeBorderRadius = BorderRadius.all(Radius.circular(12));

class StoreListScreen extends StatefulWidget {
  const StoreListScreen({super.key});

  @override
  State<StoreListScreen> createState() => _StoreListScreenState();
}

class _StoreListScreenState extends State<StoreListScreen> {
  final _searchController = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StoreProvider>(context, listen: false).loadStores();
      _loadSchedulesForSelectedDate();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _dateString {
    return '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
  }

  String get _dateLabel {
    const months = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${_selectedDate.day} ${months[_selectedDate.month]} ${_selectedDate.year}';
  }

  void _loadSchedulesForSelectedDate() {
    Provider.of<ScheduleProvider>(context, listen: false).loadSchedules(
      date: _dateString,
      forceRefresh: true,
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      locale: const Locale('id', 'ID'),
      helpText: 'PILIH TANGGAL KUNJUNGAN TOKO',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _loadSchedulesForSelectedDate();
    }
  }

  void _onSearch(String query) {
    Provider.of<StoreProvider>(
      context,
      listen: false,
    ).loadStores(search: query.trim());
  }

  void _promptCheckInFirst(Store store) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lock_clock, color: Colors.amber),
            SizedBox(width: 8),
            Text('POS Belum Terbuka'),
          ],
        ),
        content: Text(
          'Anda harus melakukan Check-In (mengambil foto toko ${store.name}) hari ini terlebih dahulu sebelum dapat menjual rokok via POS.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Nanti'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.camera_alt),
            label: const Text('Check-In Sekarang'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.brown.shade800,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius: _storeBorderRadius,
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VisitFormScreen(store: store),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeProvider = Provider.of<StoreProvider>(context);
    final scheduleProvider = Provider.of<ScheduleProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rute & Kunjungan Toko'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.alt_route),
            tooltip: 'Buka Rute & Navigasi',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const RouteNavigationScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Date Selector Bar ─────────────────────────────────────
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: _storeBorderRadius,
              border: Border.all(color: Colors.brown.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.brown.shade800,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tanggal Kunjungan:',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      Text(
                        _dateLabel,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.brown.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.edit_calendar_rounded, size: 14),
                  label: const Text(
                    'Pilih Tanggal',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: _storeBorderRadius,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Schedule & GPS Route Banner
          if (scheduleProvider.schedules.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.brown.shade800, Colors.brown.shade900],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: _storeBorderRadius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.brown.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.amber,
                    child: Icon(Icons.alt_route, color: Colors.brown, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rute Kunjungan ($_dateLabel)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${scheduleProvider.completedCount}/${scheduleProvider.totalCount} Toko Selesai Dikunjungi',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.navigation, size: 14),
                    label: const Text('Arahkan Rute'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.brown.shade900,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: _storeBorderRadius,
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RouteNavigationScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama toko pelanggan, alamat...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearch('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 0,
                  horizontal: 16,
                ),
                border: OutlineInputBorder(borderRadius: _storeBorderRadius),
              ),
              onSubmitted: _onSearch,
            ),
          ),

          // Stores List
          Expanded(
            child: storeProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () => storeProvider.loadStores(
                      search: _searchController.text.trim(),
                      forceRefresh: true,
                    ),
                    child: storeProvider.stores.isEmpty
                        ? const Center(
                            child: Text('Tidak ada data toko ditemukan.'),
                          )
                        : ListView.separated(
                            cacheExtent: 400,
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                            itemCount: storeProvider.stores.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final store = storeProvider.stores[index];
                              return RepaintBoundary(
                                child: _buildStoreCard(context, store),
                              );
                            },
                          ),
                  ),
          ),
          if (storeProvider.lastStorePage > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    onPressed: storeProvider.currentStorePage > 1
                        ? () => storeProvider.goToStorePage(storeProvider.currentStorePage - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('Sebelumnya'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  Text(
                    'Hal ${storeProvider.currentStorePage} dari ${storeProvider.lastStorePage}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  OutlinedButton.icon(
                    onPressed: storeProvider.currentStorePage < storeProvider.lastStorePage
                        ? () => storeProvider.goToStorePage(storeProvider.currentStorePage + 1)
                        : null,
                    label: const Text('Berikutnya'),
                    icon: const Icon(Icons.chevron_right, size: 18),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStoreCard(BuildContext context, Store store) {
    final isCheckedIn = store.canPos || store.isCheckedInToday;
    final hasVisitLabel = store.visitedLabel != null;

    final scheduleProvider = Provider.of<ScheduleProvider>(
      context,
      listen: false,
    );
    final schedule = scheduleProvider.schedules
        .where((s) => s.storeId == store.id)
        .firstOrNull;

    return Card(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: _storeBorderRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── HERO STORE COVER BANNER (if available) ───────────────────────
          if (store.photoUrl != null)
            Stack(
              children: [
                Image.network(
                  store.photoUrl!,
                  height: 140,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  cacheWidth: 800,
                  filterQuality: FilterQuality.low,
                  loadingBuilder: (ctx, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      height: 140,
                      color: Colors.brown.shade50,
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                  errorBuilder: (ctx, obj, e) => _buildNoPhotoHeader(store, schedule, isCheckedIn),
                ),
                // Gradient scrim overlay
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.4),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
                    ),
                  ),
                ),
                // Top floating badges: Schedule Stop & POS Status
                Positioned(
                  top: 8,
                  left: 10,
                  right: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (schedule != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                schedule.isCompleted ? Icons.check_circle : Icons.alt_route,
                                size: 12,
                                color: schedule.isCompleted ? Colors.lightGreenAccent : Colors.amberAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Stop #${schedule.sequence}${schedule.distanceFormatted.isNotEmpty ? ' • ${schedule.distanceFormatted}' : ''}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isCheckedIn
                              ? Colors.green.shade700.withValues(alpha: 0.95)
                              : Colors.orange.shade800.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 4),
                          ],
                        ),
                        child: Text(
                          isCheckedIn ? 'POS TERBUKA ✅' : 'POS TERKUNCI 🔒',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Bottom overlay: Store Name
                Positioned(
                  bottom: 8,
                  left: 12,
                  right: 12,
                  child: Text(
                    store.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          else
            _buildNoPhotoHeader(store, schedule, isCheckedIn),

          // ── CARD BODY DETAILS ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (store.ownerName != null && store.ownerName!.isNotEmpty) ...[
                  Row(
                    children: [
                      const Icon(Icons.person_outline, size: 15, color: Colors.black54),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Pemilik: ${store.ownerName}${store.phone != null && store.phone!.isNotEmpty ? ' (${store.phone})' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined, size: 15, color: Colors.black54),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        store.address,
                        style: const TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

            // Visited Label Banner
            if (hasVisitLabel)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isCheckedIn
                      ? Colors.green.shade50
                      : Colors.grey.shade100,
                  borderRadius: _storeBorderRadius,
                  border: Border.all(
                    color: isCheckedIn
                        ? Colors.green.shade300
                        : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isCheckedIn ? Icons.check_circle : Icons.history,
                      size: 16,
                      color: isCheckedIn ? Colors.green : Colors.black54,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        store.visitedLabel!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isCheckedIn
                              ? Colors.green.shade900
                              : Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: _storeBorderRadius,
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_outline, size: 16, color: Colors.red),
                    SizedBox(width: 6),
                    Text(
                      'Wajib ambil foto kunjungan untuk membuka fitur POS',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 12),
            if (store.latitude != null && store.longitude != null) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.directions, size: 16),
                      label: const Text(
                        'Rute GPS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blue.shade800,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: const RoundedRectangleBorder(
                          borderRadius: _storeBorderRadius,
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RouteNavigationScreen(
                              initialSchedule: schedule,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: const Text(
                        'Lihat Peta',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.green.shade800,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: const RoundedRectangleBorder(
                          borderRadius: _storeBorderRadius,
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MapLocationPickerScreen(
                              initialLat: store.latitude,
                              initialLng: store.longitude,
                              initialAddress: store.address,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isCheckedIn
                          ? Colors.grey.shade700
                          : Colors.brown.shade800,
                      minimumSize: const Size(0, 64),
                      shape: const RoundedRectangleBorder(
                        borderRadius: _storeBorderRadius,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VisitFormScreen(store: store),
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.camera_alt, size: 18),
                        const SizedBox(height: 4),
                        Text(
                          isCheckedIn ? 'Foto Ulang' : '1. Check-In Foto',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isCheckedIn
                          ? Colors.green.shade800
                          : Colors.grey.shade400,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 64),
                      shape: const RoundedRectangleBorder(
                        borderRadius: _storeBorderRadius,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                    onPressed: isCheckedIn
                        ? () {
                            final posProvider = Provider.of<PosProvider>(
                              context,
                              listen: false,
                            );
                            posProvider.selectStore(store);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PosScreen(store: store),
                              ),
                            );
                          }
                        : () => _promptCheckInFirst(store),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isCheckedIn ? Icons.point_of_sale : Icons.lock,
                          size: 18,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isCheckedIn ? '2. Jual (POS)' : 'Terkunci',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
);
  }

  Widget _buildNoPhotoHeader(Store store, VisitSchedule? schedule, bool isCheckedIn) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: Colors.brown.shade50.withValues(alpha: 0.7),
        border: Border(bottom: BorderSide(color: Colors.brown.shade100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (schedule != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: schedule.isCompleted ? Colors.green.shade50 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: schedule.isCompleted ? Colors.green.shade300 : Colors.blue.shade300,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    schedule.isCompleted ? Icons.check_circle : Icons.alt_route,
                    size: 13,
                    color: schedule.isCompleted ? Colors.green.shade700 : Colors.blue.shade700,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Stop #${schedule.sequence} Terjadwal Hari Ini'
                    '${schedule.distanceFormatted.isNotEmpty ? ' • ${schedule.distanceFormatted}' : ''}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: schedule.isCompleted ? Colors.green.shade900 : Colors.blue.shade900,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isCheckedIn ? Colors.green.shade100 : Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isCheckedIn ? Icons.verified_rounded : Icons.storefront_rounded,
                  color: isCheckedIn ? Colors.green.shade800 : Colors.brown.shade800,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  store.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isCheckedIn ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: _storeBorderRadius,
                  border: Border.all(
                    color: isCheckedIn ? Colors.green.shade300 : Colors.orange.shade300,
                  ),
                ),
                child: Text(
                  isCheckedIn ? 'POS TERBUKA ✅' : 'POS TERKUNCI 🔒',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isCheckedIn ? Colors.green.shade900 : Colors.orange.shade900,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
