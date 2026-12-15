import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../../config/api_constants.dart';
import 'api_client.dart';

class VisitApi {
  final ApiClient _client = ApiClient();

  Future<List<dynamic>> getVisits({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage,
    int? page,
    bool forceRefresh = false,
  }) async {
    final res = await getVisitsPaginated(
      storeId: storeId,
      userId: userId,
      date: date,
      search: search,
      hasPhoto: hasPhoto,
      perPage: perPage,
      page: page,
      forceRefresh: forceRefresh,
    );
    return res['data'] as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> getVisitsPaginated({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage,
    int? page,
    bool forceRefresh = false,
  }) async {
    final response = await _client.get(
      _client.uri(ApiConstants.visits, {
        'store_id': storeId,
        'user_id': userId,
        'date': date,
        'search': search,
        'has_photo': hasPhoto == true ? '1' : null,
        'per_page': perPage,
        'page': page,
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
    throw Exception(data['message'] ?? 'Gagal memuat kunjungan.');
  }

  Future<Map<String, dynamic>> recordVisit({
    required int storeId,
    File? photoFile,
    String? photoBase64,
    String? notes,
    double? latitude,
    double? longitude,
  }) async {
    if (photoFile != null) {
      final request = http.MultipartRequest('POST', _client.uri(ApiConstants.visits));
      request.headers.addAll(_client.headers(isMultipart: true));
      request.fields['store_id'] = storeId.toString();
      if (notes != null) request.fields['notes'] = notes;
      if (latitude != null) request.fields['latitude'] = latitude.toString();
      if (longitude != null) request.fields['longitude'] = longitude.toString();

      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));

      final streamed = await request.send().timeout(ApiClient.uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _client.invalidateGetCache();
        return data['visit'];
      }
      throw Exception(data['message'] ?? 'Gagal mencatat kunjungan.');
    } else {
      final response = await _client.post(
        _client.uri(ApiConstants.visits),
        body: jsonEncode({
          'store_id': storeId,
          'photo_base64': photoBase64,
          'notes': notes,
          'latitude': latitude,
          'longitude': longitude,
        }),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data['visit'];
      }
      throw Exception(data['message'] ?? 'Gagal mencatat kunjungan.');
    }
  }
}
