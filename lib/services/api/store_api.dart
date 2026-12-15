import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../../config/api_constants.dart';
import '../local_storage_service.dart';
import 'api_client.dart';

class StoreApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getStores({
    String? search,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _client.get(
        _client.uri(ApiConstants.stores, {'all': '1', 'search': search}),
        forceRefresh: forceRefresh,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final list = (data['data'] as List<dynamic>?) ?? [];
        if (search == null || search.isEmpty) {
          await LocalStorageService().saveStores(list);
        }
        return list;
      }
    } catch (_) {
      // Offline fallback
    }
    final cached = await LocalStorageService().getStores();
    if (search != null && search.isNotEmpty) {
      final query = search.toLowerCase();
      return cached.where((s) {
        final name = (s['name'] ?? '').toString().toLowerCase();
        final address = (s['address'] ?? '').toString().toLowerCase();
        return name.contains(query) || address.contains(query);
      }).toList();
    }
    return cached;
  }

  Future<Map<String, dynamic>> getStoresPaginated({
    int page = 1,
    int perPage = 20,
    String? search,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _client.get(
        _client.uri(ApiConstants.stores, {
          'page': page,
          'per_page': perPage,
          'search': search,
        }),
        forceRefresh: forceRefresh,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final list = (data['data'] as List<dynamic>?) ?? [];
        final meta = (data['meta'] as Map<String, dynamic>?) ?? {};
        return {
          'data': list,
          'meta': meta,
        };
      }
    } catch (_) {
      // Offline fallback
    }

    final cached = await LocalStorageService().getStores();
    var filtered = cached;
    if (search != null && search.isNotEmpty) {
      final query = search.toLowerCase();
      filtered = cached.where((s) {
        final name = (s['name'] ?? '').toString().toLowerCase();
        final address = (s['address'] ?? '').toString().toLowerCase();
        return name.contains(query) || address.contains(query);
      }).toList();
    }

    final total = filtered.length;
    final lastPage = (total / perPage).ceil().clamp(1, 999999);
    final validPage = page.clamp(1, lastPage);
    final startIndex = (validPage - 1) * perPage;
    final endIndex = (startIndex + perPage).clamp(0, total);
    final pagedData = startIndex < total ? filtered.sublist(startIndex, endIndex) : [];

    return {
      'data': pagedData,
      'meta': {
        'current_page': validPage,
        'last_page': lastPage,
        'per_page': perPage,
        'total': total,
      },
    };
  }

  String _multipartFieldValue(dynamic value) {
    if (value is bool) {
      return value ? '1' : '0';
    }
    return value.toString();
  }

  Future<Map<String, dynamic>> createStore(
    Map<String, dynamic> storeData, {
    File? photoFile,
  }) async {
    if (photoFile != null) {
      final request = http.MultipartRequest('POST', _client.uri(ApiConstants.stores));
      request.headers.addAll(_client.headers(isMultipart: true));
      storeData.forEach((key, value) {
        if (value != null) request.fields[key] = _multipartFieldValue(value);
      });
      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));
      final streamed = await request.send().timeout(ApiClient.uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _client.invalidateGetCache();
        return data['store'];
      }
      throw Exception(data['message'] ?? 'Gagal menyimpan toko.');
    }
    final response = await _client.post(
      _client.uri(ApiConstants.stores),
      body: jsonEncode(storeData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['store'];
    }
    throw Exception(data['message'] ?? 'Gagal menyimpan toko.');
  }

  Future<Map<String, dynamic>> updateStore(
    int storeId,
    Map<String, dynamic> storeData, {
    File? photoFile,
  }) async {
    final uri = _client.uri('${ApiConstants.stores}/$storeId');
    if (photoFile != null) {
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_client.headers(isMultipart: true));
      storeData.forEach((key, value) {
        if (value != null) request.fields[key] = _multipartFieldValue(value);
      });
      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));
      final streamed = await request.send().timeout(ApiClient.uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _client.invalidateGetCache();
        return data['store'];
      }
      throw Exception(data['message'] ?? 'Gagal memperbarui toko.');
    }
    final response = await _client.put(uri, body: jsonEncode(storeData));
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['store'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui toko.');
  }

  Future<void> deleteStore(int storeId) async {
    final response = await _client.delete(_client.uri('${ApiConstants.stores}/$storeId'));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    String message = 'Gagal menghapus toko.';
    try {
      final data = jsonDecode(response.body);
      if (data is Map && data['message'] is String) {
        message = data['message'] as String;
      }
    } catch (_) {}
    throw Exception(message);
  }
}
