import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/antd_app_theme.dart';
import '../../services/api_service.dart';

class InventoryHistoryScreen extends StatefulWidget {
  final bool isAdmin;
  const InventoryHistoryScreen({super.key, this.isAdmin = false});

  @override
  State<InventoryHistoryScreen> createState() => _InventoryHistoryScreenState();
}

class _InventoryHistoryScreenState extends State<InventoryHistoryScreen> {
  final ApiService _apiService = ApiService();
  final currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;
  String? _errorMessage;
  List<dynamic> _inventories = [];
  final ScrollController _scrollController = ScrollController();

  // Filter state
  DateTimeRange? _selectedDateRange;
  List<dynamic> _salesList = [];
  int? _selectedSalesId;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250) {
        _loadMore();
      }
    });
    _initData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    if (widget.isAdmin) {
      try {
        final sales = await _apiService.getSalesDropdown();
        if (mounted) {
          setState(() {
            _salesList = sales;
          });
        }
      } catch (_) {}
    }
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
    });

    try {
      final startDate = _selectedDateRange != null
          ? DateFormat('yyyy-MM-dd').format(_selectedDateRange!.start)
          : null;
      final endDate = _selectedDateRange != null
          ? DateFormat('yyyy-MM-dd').format(_selectedDateRange!.end)
          : null;

      Map<String, dynamic> res;
      if (widget.isAdmin) {
        res = await _apiService.getAdminInventoryPaginated(
          userId: _selectedSalesId,
          startDate: startDate,
          endDate: endDate,
          page: 1,
        );
      } else {
        res = await _apiService.getSalesInventoryHistoryPaginated(
          startDate: startDate,
          endDate: endDate,
          page: 1,
        );
      }

      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? 1;
      final lastPage = meta['last_page'] as int? ?? 1;

      if (!mounted) return;
      setState(() {
        _inventories = rawList;
        _currentPage = currentPage;
        _hasMore = currentPage < lastPage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    try {
      final nextPage = _currentPage + 1;
      final startDate = _selectedDateRange != null
          ? DateFormat('yyyy-MM-dd').format(_selectedDateRange!.start)
          : null;
      final endDate = _selectedDateRange != null
          ? DateFormat('yyyy-MM-dd').format(_selectedDateRange!.end)
          : null;

      Map<String, dynamic> res;
      if (widget.isAdmin) {
        res = await _apiService.getAdminInventoryPaginated(
          userId: _selectedSalesId,
          startDate: startDate,
          endDate: endDate,
          page: nextPage,
        );
      } else {
        res = await _apiService.getSalesInventoryHistoryPaginated(
          startDate: startDate,
          endDate: endDate,
          page: nextPage,
        );
      }

      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? nextPage;
      final lastPage = meta['last_page'] as int? ?? nextPage;

      if (!mounted) return;
      setState(() {
        _currentPage = currentPage;
        _hasMore = currentPage < lastPage;
        _inventories.addAll(rawList);
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: now.add(const Duration(days: 30)),
      initialDateRange: _selectedDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 14)),
            end: now,
          ),
      helpText: 'PILIH RENTANG TANGGAL RIWAYAT',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );

    if (picked != null) {
      setState(() {
        _selectedDateRange = picked;
      });
      _loadHistory();
    }
  }

  Future<void> _showSalesPicker() async {
    final actions = <AntdSheetAction>[
      AntdSheetAction(
        title: const Text('Semua Sales Rep'),
        onTap: (_) {
          setState(() => _selectedSalesId = null);
          _loadHistory();
        },
      ),
      ..._salesList.map(
        (s) => AntdSheetAction(
          title: Text(s['name'] as String),
          onTap: (_) {
            setState(() => _selectedSalesId = s['id'] as int);
            _loadHistory();
          },
        ),
      ),
    ];
    await AntdActionSheet.show(actions, cancelText: const Text('Batal'));
  }

  void _clearFilter() {
    setState(() {
      _selectedDateRange = null;
      _selectedSalesId = null;
    });
    _loadHistory();
  }

  String _salesName(int? id) {
    if (id == null) return 'Semua Sales Rep';
    for (final s in _salesList) {
      if (s['id'] == id) return s['name'] as String;
    }
    return 'Semua Sales Rep';
  }

  String _formatDate(String dateStr) {
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return dateStr;
    }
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
            onBack: () => Navigator.of(context).maybePop(),
            backIcon: const AntdIcon(icon: AntdIcons.left),
            title: Text(
              widget.isAdmin
                  ? 'Riwayat Stok Kanvas (Admin)'
                  : 'Riwayat Barang Bawaan',
            ),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
            ),
            right: AntdIcon(
              icon: AntdIcons.loop,
              onTap: _loadHistory,
              style: const AntdIconStyle(color: Colors.white),
            ),
          ),

          // ── Filter Bar ─────────────────────────────────────────────
          AntdBox(
            style: AntdBoxStyle(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: token.colorBgContainer,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    // Date Range Picker Button
                    Expanded(
                      child: AntdBox(
                        onTap: _pickDateRange,
                        style: AntdBoxStyle(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          radius: BorderRadius.circular(10),
                          color: _selectedDateRange != null
                              ? Colors.brown.shade50
                              : Colors.grey.shade50,
                          border: Border.all(
                            color: _selectedDateRange != null
                                ? Colors.brown.shade700
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            AntdIcon(
                              icon: AntdIcons.calendar,
                              style: AntdIconStyle(
                                size: 16,
                                color: _selectedDateRange != null
                                    ? Colors.brown.shade800
                                    : Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _selectedDateRange != null
                                    ? '${DateFormat('d MMM', 'id_ID').format(_selectedDateRange!.start)} - ${DateFormat('d MMM yyyy', 'id_ID').format(_selectedDateRange!.end)}'
                                    : 'Semua Tanggal (Filter Rentang)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: _selectedDateRange != null
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: _selectedDateRange != null
                                      ? Colors.brown.shade900
                                      : Colors.grey.shade700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_selectedDateRange != null || _selectedSalesId != null) ...[
                      const SizedBox(width: 8),
                      AntdIcon(
                        icon: AntdIcons.closeCircle,
                        style: const AntdIconStyle(
                          size: 20,
                          color: Colors.grey,
                        ),
                        onTap: _clearFilter,
                      ),
                    ],
                  ],
                ),
                // Admin: Sales Selector
                if (widget.isAdmin && _salesList.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AntdBox(
                    onTap: _showSalesPicker,
                    style: AntdBoxStyle(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      radius: BorderRadius.circular(10),
                      color: Colors.grey.shade50,
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        const AntdIcon(
                          icon: AntdIcons.user,
                          style: AntdIconStyle(
                            size: 18,
                            color: BaccoColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pilih Sales',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                              Text(
                                _salesName(_selectedSalesId),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const AntdIcon(icon: AntdIcons.down),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const AntdDivider(),

          // ── Inventories List ───────────────────────────────────────
          Expanded(
            child: _isLoading
                ? const Center(child: AntdLoading(circular: true))
                : _errorMessage != null
                ? _buildErrorView()
                : _inventories.isEmpty
                ? _buildEmptyView()
                : RefreshIndicator(
                    onRefresh: _loadHistory,
                    child: ListView.separated(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(12),
                      itemCount: _inventories.length + (_isLoadingMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        if (index == _inventories.length) {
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
                        final inv = _inventories[index] as Map<String, dynamic>;
                        return _buildInventoryCard(inv);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryCard(Map<String, dynamic> inv) {
    final token = AntdTheme.ofToken(context);
    final dateStr = inv['date'] as String? ?? '-';
    final notes = inv['notes'] as String?;
    final totalCarried = inv['total_carried'] as int? ?? 0;
    final totalSold = inv['total_sold'] as int? ?? 0;
    final totalRemaining = inv['total_remaining'] as int? ??
        (totalCarried - totalSold);
    final items = (inv['items'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final userName = inv['user_name'] as String?;
    final userPhone = inv['user_phone'] as String?;

    return AntdBox(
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
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: CircleAvatar(
            backgroundColor: Colors.brown.shade50,
            child: Icon(
              Icons.inventory_2_rounded,
              color: Colors.brown.shade800,
              size: 22,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  _formatDate(dateStr),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: totalRemaining == 0
                      ? Colors.green.shade50
                      : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: totalRemaining == 0
                        ? Colors.green.shade200
                        : Colors.orange.shade200,
                  ),
                ),
                child: Text(
                  totalRemaining == 0 ? 'Habis / Selesai' : 'Ada Sisa',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: totalRemaining == 0
                        ? Colors.green.shade800
                        : Colors.orange.shade800,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.isAdmin && userName != null) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, size: 14, color: Colors.black54),
                    const SizedBox(width: 4),
                    Text(
                      userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                    if (userPhone != null && userPhone.isNotEmpty)
                      Text(
                        ' ($userPhone)',
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              // Stats Pill
              Row(
                children: [
                  _statBadge('Dibawa', '$totalCarried', Colors.brown.shade700, Colors.brown.shade50),
                  const SizedBox(width: 8),
                  _statBadge('Terjual', '$totalSold', Colors.blue.shade700, Colors.blue.shade50),
                  const SizedBox(width: 8),
                  _statBadge(
                    'Sisa',
                    '$totalRemaining',
                    totalRemaining > 0 ? Colors.green.shade700 : Colors.grey.shade600,
                    totalRemaining > 0 ? Colors.green.shade50 : Colors.grey.shade100,
                  ),
                ],
              ),
              if (notes != null && notes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Catatan: $notes',
                  style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.black54),
                ),
              ],
            ],
          ),
          children: [
            const AntdDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rincian Produk Bawaan:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...items.map((item) {
                    final name = item['product_name'] as String? ?? '-';
                    final sku = item['product_sku'] as String? ?? '-';
                    final carried = item['quantity_carried'] as int? ?? 0;
                    final sold = item['quantity_sold'] as int? ?? 0;
                    final remaining = item['remaining'] as int? ?? (carried - sold);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text('SKU: $sku', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Bawa: $carried  |  Laku: $sold',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Sisa: $remaining btg',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: remaining > 0 ? Colors.green.shade700 : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBadge(String label, String value, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textColor.withAlpha(60)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: AntdEmpty(
        image: Icon(
          Icons.inventory_2_outlined,
          size: 64,
          color: Colors.grey.shade400,
        ),
        description: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Text(
              'Belum Ada Riwayat Stok Bawaan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 6),
            Text(
              'Riwayat stok bawaan harian sales akan tercatat otomatis setiap kali sales menginput stok bawaan kanvas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AntdIcon(
            icon: AntdIcons.exclamationCircle,
            style: AntdIconStyle(size: 48, color: Colors.red.shade400),
          ),
          const SizedBox(height: 12),
          Text(_errorMessage!, textAlign: TextAlign.center, style: TextStyle(color: Colors.red.shade700)),
          const SizedBox(height: 12),
          AntdButton(onTap: _loadHistory, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}
