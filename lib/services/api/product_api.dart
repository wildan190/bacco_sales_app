import 'dart:convert';

import '../../config/api_constants.dart';
import '../local_storage_service.dart';
import 'api_client.dart';

class ProductApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getProducts({
    String? search,
    bool inStock = false,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _client.get(
        _client.uri(ApiConstants.products, {
          'all': '1',
          'search': search,
          'in_stock': inStock ? '1' : null,
        }),
        forceRefresh: forceRefresh,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final list = (data['data'] as List<dynamic>?) ?? [];
        if (search == null || search.isEmpty) {
          await LocalStorageService().saveProducts(list);
        }
        return list;
      }
    } catch (_) {
      // Offline fallback
    }
    final cached = await LocalStorageService().getProducts();
    if (search != null && search.isNotEmpty) {
      final query = search.toLowerCase();
      return cached.where((p) {
        final name = (p['name'] ?? '').toString().toLowerCase();
        final sku = (p['sku'] ?? '').toString().toLowerCase();
        return name.contains(query) || sku.contains(query);
      }).toList();
    }
    return cached;
  }

  Future<Map<String, dynamic>> createProduct(Map<String, dynamic> productData) async {
    final response = await _client.post(
      _client.uri(ApiConstants.products),
      body: jsonEncode(productData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['product'];
    }
    throw Exception(data['message'] ?? 'Gagal membuat produk.');
  }

  Future<Map<String, dynamic>> updateProduct(int productId, Map<String, dynamic> productData) async {
    final response = await _client.put(
      _client.uri(ApiConstants.product(productId)),
      body: jsonEncode(productData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['product'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui produk.');
  }

  Future<Map<String, dynamic>> scanProductBarcode(int productId, String barcode) async {
    final response = await _client.post(
      _client.uri(ApiConstants.scanBarcode(productId)),
      body: jsonEncode({'barcode': barcode}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal scan barcode.');
  }

  Future<Map<String, dynamic>> generateProductStock(int productId, int quantity, {String? prefix}) async {
    final response = await _client.post(
      _client.uri(ApiConstants.generateStock(productId)),
      body: jsonEncode({'quantity': quantity, 'prefix': prefix}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal generate barcode.');
  }
}
