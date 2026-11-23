import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
import '../../models/visit_schedule.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/store_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/schedule_route_banner.dart';
import '../../widgets/store_card_widget.dart';
import 'route_navigation_screen.dart';

class StoreListScreen extends StatefulWidget {
  const StoreListScreen({super.key});

  @override
  State<StoreListScreen> createState() => _StoreListScreenState();
}

class _StoreListScreenState extends State<StoreListScreen> {
  final _searchController = AntdInputController();
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StoreProvider>(context, listen: false).loadStores();
      Provider.of<ScheduleProvider>(context, listen: false).loadSchedules();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    Provider.of<StoreProvider>(
      context,
      listen: false,
    ).loadStores(search: query.trim());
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
            title: const Text('Rute & Kunjungan Toko'),
            right: AntdIcon(
              child: const Icon(Icons.alt_route, color: Colors.white),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RouteNavigationScreen(),
                  ),
                );
              },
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
          AntdTabs(
            activeValue: _activeTab,
            onChange: (value, index) => setState(() => _activeTab = index),
            style: const AntdTabsStyle(
              tabStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                padding: EdgeInsets.symmetric(vertical: 10),
                textStyle: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              activeTitleStyle: AntdBoxStyle(
                padding: EdgeInsets.symmetric(vertical: 10),
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              indicatorStyle: AntdBoxStyle(color: BaccoColors.accent, height: 2),
            ),
            tabs: [
              AntdTab(
                value: 0,
                title: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.storefront_rounded, size: 20, color: Colors.white70),
                    SizedBox(height: 2),
                    Text('Toko'),
                  ],
                ),
              ),
              AntdTab(
                value: 1,
                title: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_note_rounded, size: 20, color: Colors.white70),
                    SizedBox(height: 2),
                    Text('Jadwal'),
                  ],
                ),
              ),
            ],
          ),
          Expanded(
            child: IndexedStack(
              index: _activeTab,
              children: [_buildStoreTab(), const SalesScheduleTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoreTab() {
    final storeProvider = Provider.of<StoreProvider>(context);
    final scheduleProvider = Provider.of<ScheduleProvider>(context);
    final token = AntdTheme.ofToken(context);

    return Column(
      children: [
        // Schedule & GPS Route Banner Widget
        ScheduleRouteBanner(scheduleProvider: scheduleProvider),

        // Search Bar
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: AntdInput(
            controller: _searchController,
            placeholder: const Text('Cari nama toko pelanggan, alamat...'),
            prefix: const AntdIcon(icon: AntdIcons.search),
            clearable: false,
            suffix: _searchController.text.isNotEmpty
                ? AntdIcon(
                    icon: AntdIcons.closeCircle,
                    onTap: () {
                      _searchController.clear();
                      _onSearch('');
                    },
                  )
                : null,
            onSubmitted: _onSearch,
            style: AntdInputStyle(
              bodyStyle: AntdBoxStyle(
                color: token.colorBgContainer,
                radius: 12.radius.all,
                border: Border.all(color: Colors.grey.shade300),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
        ),

        // Stores List
        Expanded(
          child: storeProvider.isLoading
              ? const Center(child: AntdLoading())
              : RefreshIndicator(
                  onRefresh: () => storeProvider.loadStores(
                    search: _searchController.text.trim(),
                    forceRefresh: true,
                  ),
                  child: storeProvider.stores.isEmpty
                      ? const Center(
                          child: AntdEmpty(
                            description: Text('Tidak ada data toko ditemukan.'),
                          ),
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          cacheExtent: 1200,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          itemCount: storeProvider.stores.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final store = storeProvider.stores[index];
                            return StoreCardWidget(
                              key: ValueKey('store_${store.id}'),
                              store: store,
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }
}

/// Tab "Jadwal": menampilkan daftar jadwal kunjungan sales
/// untuk tanggal yang dipilih (termasuk tanggal ke depan).
class SalesScheduleTab extends StatefulWidget {
  const SalesScheduleTab({super.key});

  @override
  State<SalesScheduleTab> createState() => _SalesScheduleTabState();
}

class _SalesScheduleTabState extends State<SalesScheduleTab>
    with AutomaticKeepAliveClientMixin {
  final ApiService _apiService = ApiService();

  DateTime _selectedDate = DateTime.now();
  List<VisitSchedule> _schedules = [];
  bool _isLoading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  String _dateParam(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _loadSchedules() async {
    setState(() => _isLoading = true);

    try {
      final raw = await _apiService.getSchedules(date: _dateParam(_selectedDate));
      if (!mounted) return;
      setState(() {
        _schedules = raw
            .map((e) => VisitSchedule.fromJson(e as Map<String, dynamic>))
            .toList();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _schedules = [];
        _isLoading = false;
      });
    }
  }

  void _shiftDay(int days) {
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day + days,
      );
    });
    _loadSchedules();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadSchedules();
    }
  }

  int get _dayDiff {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    return selected.difference(today).inDays;
  }

  String get _relativeLabel {
    switch (_dayDiff) {
      case 0:
        return 'Hari Ini';
      case 1:
        return 'Besok';
      case -1:
        return 'Kemarin';
    }
    return _dayDiff > 0 ? '$_dayDiff hari lagi' : '${-_dayDiff} hari lalu';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Column(
      children: [
        // ── Date Navigator ─────────────────────────────────────────────
        Container(
          color: BaccoColors.primary,
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
          child: Row(
            children: [
              AntdIcon(
                child: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                onTap: () => _shiftDay(-1),
              ),
              Expanded(
                child: AntdBox(
                  onTap: _pickDate,
                  style: AntdBoxStyle(
                    color: Colors.white.withValues(alpha: 0.12),
                    radius: 20.radius.all,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    alignment: Alignment.center,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_relativeLabel • ${DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      if (_schedules.isNotEmpty || !_isLoading)
                        Text(
                          '${_schedules.length} toko dijadwalkan',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              AntdIcon(
                child: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                onTap: () => _shiftDay(1),
              ),
            ],
          ),
        ),

        // ── Quick Jump ─────────────────────────────────────────────────
        Container(
          width: double.infinity,
          color: Colors.brown.shade50,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              _quickChip('Hari Ini', 0),
              const SizedBox(width: 8),
              _quickChip('Besok', 1),
              const SizedBox(width: 8),
              _quickChip('Lusa', 2),
            ],
          ),
        ),

        // ── List ───────────────────────────────────────────────────────
        Expanded(
          child: _isLoading
              ? const Center(child: AntdLoading())
              : RefreshIndicator(
                  onRefresh: _loadSchedules,
                  child: _schedules.isEmpty
                      ? _buildEmpty()
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                          itemCount: _schedules.length,
                          itemBuilder: (context, index) =>
                              _buildScheduleCard(_schedules[index]),
                        ),
                ),
        ),
      ],
    );
  }

  Widget _quickChip(String label, int dayOffset) {
    final isActive = _dayDiff == dayOffset;
    return AntdTag(
      color: AntdColor.primary,
      round: true,
      fill: isActive ? AntdTagFill.solid : AntdTagFill.outline,
      onTap: () {
        final now = DateTime.now();
        setState(() {
          _selectedDate = DateTime(
            now.year,
            now.month,
            now.day + dayOffset,
          );
        });
        _loadSchedules();
      },
      child: Text(label),
    );
  }

  Widget _buildScheduleCard(VisitSchedule s) {
    final statusColor = s.isCompleted
        ? Colors.green.shade600
        : s.status == 'cancelled'
        ? Colors.red.shade600
        : Colors.orange.shade600;
    final statusLabel = s.isCompleted
        ? 'Selesai'
        : s.status == 'cancelled'
        ? 'Dibatalkan'
        : 'Pending';
    final statusIcon = s.isCompleted
        ? Icons.check_circle_rounded
        : s.status == 'cancelled'
        ? Icons.cancel_rounded
        : Icons.schedule_rounded;
    final token = AntdTheme.ofToken(context);

    return AntdBox(
      style: AntdBoxStyle(
        margin: const EdgeInsets.only(bottom: 10),
        color: token.colorBgContainer,
        radius: 12.radius.all,
        border: Border.all(color: Colors.grey.shade200),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      child: Row(
        children: [
          AntdBox(
            style: AntdBoxStyle(
              color: Colors.brown.shade50,
              radius: 20.radius.all,
              size: 40,
              alignment: Alignment.center,
            ),
            child: Text(
              '${s.sequence}',
              style: TextStyle(
                color: Colors.brown.shade800,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.storeName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  s.storeAddress,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (s.notes != null && s.notes!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Catatan: ${s.notes}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue.shade700,
                      fontStyle: FontStyle.italic,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          AntdBox(
            style: AntdBoxStyle(
              color: statusColor.withValues(alpha: 0.12),
              radius: 12.radius.all,
              border: Border.all(color: statusColor.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 12, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.12),
        const AntdEmpty(
          description: Text('Belum ada jadwal\npada tanggal ini'),
        ),
      ],
    );
  }
}
