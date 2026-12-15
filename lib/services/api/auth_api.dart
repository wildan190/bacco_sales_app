import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../config/api_constants.dart';
import 'api_client.dart';

class AuthApi {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _client.post(
      _client.uri(ApiConstants.login),
      body: jsonEncode({
        'email': email,
        'password': password,
        'device_name': 'flutter_bacco_app',
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      await _client.setToken(data['token']);
      return data;
    }
    throw Exception(data['message'] ?? 'Login gagal.');
  }

  Future<void> logout() async {
    try {
      await _client.post(_client.uri(ApiConstants.logout));
    } catch (_) {}
    await _client.setToken(null);
  }

  Future<Map<String, dynamic>> getMe({bool forceRefresh = false}) async {
    final response = await _client.get(
      _client.uri(ApiConstants.me),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['user'];
    }
    throw Exception(data['message'] ?? 'Gagal mengambil profil.');
  }

  Future<bool> pingServer() async {
    try {
      final response = await http
          .get(_client.uri(ApiConstants.me), headers: _client.headers())
          .timeout(const Duration(seconds: 4));
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> syncOfflineData(Map<String, dynamic> payload) async {
    final response = await _client.post(
      _client.uri('/sync/offline-data'),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _client.invalidateGetCache();
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal memproses sinkronisasi offline.');
  }
}
