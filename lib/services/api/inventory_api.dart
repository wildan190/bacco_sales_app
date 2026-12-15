import 'dart:convert';

import '../../config/api_constants.dart';
import '../local_storage_service.dart';
import 'api_client.dart';

class InventoryApi {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getSalesInventory({String? date}) async {
    final response = await _client.get(
      _client.uri(ApiConstants.salesInventory, {'date': date}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal mengambil stok bawaan.');
  }

  Future<Map<String, dynamic>> saveSalesInventory(Map<String, dynamic> payload) async {
    final response = await _client.post(
      _client.uri(ApiConstants.salesInventory),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal menyimpan stok bawaan.');
  }

  Future<Map<String, dynamic>> getSalesInventoryProducts() async {
    try {
      final response = await _client.get(
        _client.uri(ApiConstants.salesInventoryProducts),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final result = data as Map<String, dynamic>;
        await LocalStorageService().saveCarriedProducts(result);
        return result;
      }
    } catch (_) {
      // Offline fallback
    }
    final cached = await LocalStorageService().getCarriedProducts();
    if (cached != null) {
      return cached;
    }
    throw Exception('Gagal mengambil stok bawaan untuk POS (Offline).');
  }

  Future<List<dynamic>> getSalesInventoryHistory({
    int? page,
    int? perPage,
    String? startDate,
    String? endDate,
  }) async {
    final res = await getSalesInventoryHistoryPaginated(
      page: page,
      perPage: perPage,
      startDate: startDate,
      endDate: endDate,
    );
    return res['data'] as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> getSalesInventoryHistoryPaginated({
    int? page,
    int? perPage,
    String? startDate,
    String? endDate,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.salesInventoryHistory, {
        'page': page,
        'per_page': perPage,
        'start_date': startDate,
        'end_date': endDate,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return {
        'data': data['data'] ?? data['inventories'] ?? [],
        'meta': data['meta'] ?? {},
      };
    }
    throw Exception(data['message'] ?? 'Gagal mengambil riwayat stok bawaan.');
  }

  Future<List<dynamic>> getAdminInventory({
    int? page,
    int? perPage,
    int? userId,
    String? date,
    String? startDate,
    String? endDate,
  }) async {
    final res = await getAdminInventoryPaginated(
      page: page,
      perPage: perPage,
      userId: userId,
      date: date,
      startDate: startDate,
      endDate: endDate,
    );
    return res['data'] as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> getAdminInventoryPaginated({
    int? page,
    int? perPage,
    int? userId,
    String? date,
    String? startDate,
    String? endDate,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.adminInventory, {
        'page': page,
        'per_page': perPage,
        'user_id': userId,
        'date': date,
        'start_date': startDate,
        'end_date': endDate,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return {
        'data': data['data'] ?? data['inventories'] ?? [],
        'meta': data['meta'] ?? {},
      };
    }
    throw Exception(data['message'] ?? 'Gagal mengambil inventaris.');
  }
}
