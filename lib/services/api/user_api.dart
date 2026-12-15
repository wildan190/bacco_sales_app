import 'dart:convert';

import '../../config/api_constants.dart';
import 'api_client.dart';

class UserApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getAdminUsers({bool forceRefresh = false}) async {
    final response = await _client.get(
      _client.uri(ApiConstants.adminUsers),
      forceRefresh: forceRefresh,
    );
    final dynamic data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      if (data is List) {
        return data;
      }
      if (data is Map<String, dynamic>) {
        if (data['data'] is List) {
          return data['data'] as List;
        }
        if (data['data'] is Map && (data['data'] as Map)['data'] is List) {
          return (data['data'] as Map)['data'] as List;
        }
        if (data['users'] is List) {
          return data['users'] as List;
        }
      }
      return [];
    }
    throw Exception(data is Map ? (data['message'] ?? 'Gagal memuat user.') : 'Gagal memuat user.');
  }

  Future<List<dynamic>> getSalesDropdown({bool forceRefresh = false}) async {
    final response = await _client.get(
      _client.uri(ApiConstants.adminSalesUsers),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['data'] ?? [];
    }
    throw Exception(data['message'] ?? 'Gagal memuat daftar sales.');
  }

  Future<Map<String, dynamic>> createSalesUser(Map<String, dynamic> userData) async {
    final response = await _client.post(
      _client.uri(ApiConstants.adminUsers),
      body: jsonEncode(userData),
    );
    final dynamic data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _client.invalidateGetCache();
      if (data is Map<String, dynamic>) {
        if (data['user'] is Map<String, dynamic>) {
          return data['user'] as Map<String, dynamic>;
        }
        if (data['data'] is Map<String, dynamic>) {
          return data['data'] as Map<String, dynamic>;
        }
        return data;
      }
      return {};
    }
    String errorMsg = 'Gagal mendaftarkan user.';
    if (data is Map<String, dynamic>) {
      if (data['errors'] != null && data['errors'] is Map) {
        final errorsMap = data['errors'] as Map;
        final firstKey = errorsMap.keys.firstOrNull;
        if (firstKey != null && errorsMap[firstKey] is List && (errorsMap[firstKey] as List).isNotEmpty) {
          errorMsg = errorsMap[firstKey].first.toString();
        }
      } else if (data['message'] != null) {
        errorMsg = data['message'].toString();
      }
    }
    throw Exception(errorMsg);
  }

  Future<Map<String, dynamic>> updateAdminUser(int userId, Map<String, dynamic> userData) async {
    final response = await _client.put(
      _client.uri('${ApiConstants.adminUsers}/$userId'),
      body: jsonEncode(userData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _client.invalidateGetCache();
      return data['user'] ?? data;
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui user.');
  }

  Future<void> changeSalesPassword(int userId, String newPassword) async {
    await updateAdminUser(userId, {'password': newPassword});
  }
}
