import 'dart:convert';

import '../../config/api_constants.dart';
import 'api_client.dart';

class OrderApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getOrders({
    int? page,
    int? perPage,
    String? search,
    String? date,
    bool forceRefresh = false,
  }) async {
    final res = await getOrdersPaginated(
      page: page,
      perPage: perPage,
      search: search,
      date: date,
      forceRefresh: forceRefresh,
    );
    return res['data'] as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> getOrdersPaginated({
    int? page,
    int? perPage,
    String? search,
    String? date,
    bool forceRefresh = false,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.orders, {
        'page': page,
        'per_page': perPage,
        'search': search,
        'date': date,
      }),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return {
        'data': data['data'] ?? [],
        'meta': data['meta'] ?? {},
      };
    }
    throw Exception(data['message'] ?? 'Gagal memuat transaksi.');
  }

  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> orderPayload) async {
    final response = await _client.post(
      _client.uri(ApiConstants.orders),
      body: jsonEncode(orderPayload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal menyelesaikan transaksi.');
  }

  Future<Map<String, dynamic>> getReceipt(
    int orderId, {
    bool forceRefresh = false,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.orderReceipt(orderId)),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['receipt'];
    }
    throw Exception(data['message'] ?? 'Gagal memuat struk.');
  }
}
