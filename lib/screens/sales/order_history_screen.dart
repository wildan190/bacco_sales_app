import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';
import 'package:intl/intl.dart';
import '../../config/antd_app_theme.dart';
import '../../models/order.dart';
import '../../services/api_service.dart';
import 'receipt_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final ApiService _apiService = ApiService();
  final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final ScrollController _scrollController = ScrollController();

  List<Order> _orders = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250) {
        _loadMoreOrders();
      }
    });
    _loadOrders();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
    });

    try {
      final res = await _apiService.getOrdersPaginated(
        page: 1,
        forceRefresh: forceRefresh,
      );
      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? 1;
      final lastPage = meta['last_page'] as int? ?? 1;

      setState(() {
        _orders = rawList.map((i) => Order.fromJson(i as Map<String, dynamic>)).toList();
        _currentPage = currentPage;
        _hasMore = currentPage < lastPage;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMoreOrders() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    try {
      final nextPage = _currentPage + 1;
      final res = await _apiService.getOrdersPaginated(
        page: nextPage,
      );
      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? nextPage;
      final lastPage = meta['last_page'] as int? ?? nextPage;

      final moreItems = rawList.map((i) => Order.fromJson(i as Map<String, dynamic>)).toList();

      setState(() {
        _orders.addAll(moreItems);
        _currentPage = currentPage;
        _hasMore = currentPage < lastPage;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _openReceipt(Order order) async {
    try {
      final receiptData = await _apiService.getReceipt(order.id);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReceiptScreen(order: order, receiptData: receiptData),
          ),
        );
      }
    } catch (e) {
      AntdToast.show(
        'Gagal memuat struk: $e',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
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
            title: const Text('Riwayat Transaksi POS'),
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
          Expanded(
            child: _isLoading
                ? const Center(child: AntdLoading())
                : RefreshIndicator(
                    onRefresh: () => _loadOrders(forceRefresh: true),
                    child: _orders.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: MediaQuery.of(context).size.height * 0.15),
                              AntdEmpty(
                                description: Text(_errorMessage ?? 'Belum ada transaksi.'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(12),
                            itemCount: _orders.length + (_isLoadingMore ? 1 : 0),
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index == _orders.length) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  alignment: Alignment.center,
                                  child: const AntdLoading(),
                                );
                              }
                              final order = _orders[index];
                              return AntdBox(
                                style: AntdBoxStyle(
                                  color: token.colorBgContainer,
                                  radius: 12.radius.all,
                                  padding: 12.all,
                                  border: Border.all(color: Colors.grey.shade200),
                                  shadows: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                onTap: () => _openReceipt(order),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    AntdBox(
                                      style: AntdBoxStyle(
                                        color: Colors.green.shade100,
                                        radius: 20.radius.all,
                                        size: 40,
                                        alignment: Alignment.center,
                                      ),
                                      child: const AntdIcon(
                                        icon: AntdIcons.receipt,
                                        style: AntdIconStyle(color: Colors.green),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            order.invoiceNumber,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          ),
                                          Text('Toko: ${order.storeName ?? "-"}'),
                                          Text(
                                            'Total: ${currencyFormatter.format(order.totalAmount)} • Kembalian: ${currencyFormatter.format(order.changeDue)}',
                                            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AntdIcon(
                                      child: const Icon(Icons.print, color: Colors.brown),
                                      onTap: () => _openReceipt(order),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
