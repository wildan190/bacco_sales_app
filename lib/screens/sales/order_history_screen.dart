import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat struk: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi POS'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadOrders(forceRefresh: true),
              child: _orders.isEmpty
                  ? Center(
                      child: Text(_errorMessage ?? 'Belum ada transaksi.'),
                    )
                  : ListView.separated(
                      controller: _scrollController,
                      cacheExtent: 400,
                      padding: const EdgeInsets.all(12),
                      itemCount: _orders.length + (_isLoadingMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index == _orders.length) {
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.brown),
                            ),
                          );
                        }
                        final order = _orders[index];
                        return RepaintBoundary(
                          child: Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green.shade100,
                                child: const Icon(Icons.receipt, color: Colors.green),
                              ),
                              title: Text(
                                order.invoiceNumber,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Toko: ${order.storeName ?? "-"}'),
                                  Text(
                                    'Total: ${currencyFormatter.format(order.totalAmount)} • Kembalian: ${currencyFormatter.format(order.changeDue)}',
                                    style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
                                  ),
                                ],
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.print, color: Colors.brown),
                                tooltip: 'Lihat & Print Struk',
                                onPressed: () => _openReceipt(order),
                              ),
                              onTap: () => _openReceipt(order),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
