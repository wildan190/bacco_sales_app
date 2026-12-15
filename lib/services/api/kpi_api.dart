import 'dart:convert';

import '../../config/api_constants.dart';
import 'api_client.dart';

class KpiApi {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getSalesKpi({bool forceRefresh = false}) async {
    final response = await _client.get(
      _client.uri(ApiConstants.salesMyTarget),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['kpi'];
    }
    throw Exception(data['message'] ?? 'Gagal memuat data KPI.');
  }

  Future<Map<String, dynamic>> getAdminRevenueReport({
    int? month,
    int? year,
    bool forceRefresh = false,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.adminRevenue, {'month': month, 'year': year}),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal memuat laporan revenue.');
  }

  Future<void> saveTarget(Map<String, dynamic> targetData) async {
    final response = await _client.post(
      _client.uri(ApiConstants.adminTargets),
      body: jsonEncode(targetData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw Exception(data['message'] ?? 'Gagal menyimpan target.');
  }
}
