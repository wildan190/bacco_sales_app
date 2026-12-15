import 'dart:convert';

import '../../config/api_constants.dart';
import '../local_storage_service.dart';
import 'api_client.dart';

class ScheduleApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getSchedules({
    String? date,
    String? status,
    int? userId,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _client.get(
        _client.uri(ApiConstants.schedules, {
          'date': date,
          'status': status,
          'user_id': userId,
        }),
        forceRefresh: forceRefresh,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final list = (data['data'] as List<dynamic>?) ?? [];
        await LocalStorageService().saveSchedules(list);
        return list;
      }
    } catch (_) {
      // Offline fallback
    }
    return LocalStorageService().getSchedules();
  }

  Future<Map<String, dynamic>> createSchedule(Map<String, dynamic> scheduleData) async {
    final response = await _client.post(
      _client.uri(ApiConstants.schedules),
      body: jsonEncode(scheduleData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedule'];
    }
    throw Exception(data['message'] ?? 'Gagal membuat jadwal.');
  }

  Future<List<dynamic>> bulkAssignSchedules(Map<String, dynamic> payload) async {
    final response = await _client.post(
      _client.uri(ApiConstants.adminBulkSchedules),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedules'] ?? [];
    }
    throw Exception(data['message'] ?? 'Gagal membuat jadwal rute bulk.');
  }

  Future<Map<String, dynamic>> updateSchedule(int scheduleId, Map<String, dynamic> payload) async {
    final response = await _client.put(
      _client.uri('${ApiConstants.schedules}/$scheduleId'),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedule'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui jadwal.');
  }

  Future<void> deleteSchedule(int scheduleId) async {
    final response = await _client.delete(_client.uri('${ApiConstants.schedules}/$scheduleId'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Gagal menghapus jadwal.');
    }
  }
}
