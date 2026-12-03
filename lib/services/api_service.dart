import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kDebugMode, kReleaseMode;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_constants.dart';
import 'expiring_memory_cache.dart';
import 'local_storage_service.dart';
import 'offline_sync_service.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _token;
  String _baseUrl = ApiConstants.defaultBaseUrl;
  final ExpiringMemoryCache<http.Response> _getResponseCache =
      ExpiringMemoryCache(
        ttl: _getCacheTtl,
        maxEntries: _maxCachedGetResponses,
      );
  int _authCacheScope = 0;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  static const Duration _timeout = Duration(seconds: 15);
  static const Duration _uploadTimeout = Duration(seconds: 90);
  static const Duration _getCacheTtl = Duration(seconds: 30);
  static const int _maxCachedGetResponses = 24;
  static const int _maxCachedResponseBytes = 256 * 1024;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    final savedBaseUrl = prefs.getString('api_base_url');

    if (kReleaseMode || !kDebugMode) {
      // In release mode, default to productionBaseUrl.
      // If saved URL is empty, localhost, or emulator loopback, force productionBaseUrl.
      if (savedBaseUrl == null ||
          savedBaseUrl.isEmpty ||
          savedBaseUrl.contains('localhost') ||
          savedBaseUrl.contains('127.0.0.1') ||
          savedBaseUrl.contains('10.0.2.2')) {
        _baseUrl = ApiConstants.productionBaseUrl;
      } else {
        _baseUrl = savedBaseUrl;
      }
    } else {
      if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
        _baseUrl = savedBaseUrl;
      }
    }
  }

  Future<void> setBaseUrl(String url) async {
    final normalizedUrl = url.endsWith('/')
        ? url.substring(0, url.length - 1)
        : url;
    if (_baseUrl != normalizedUrl) {
      _baseUrl = normalizedUrl;
      _authCacheScope++;
      _invalidateGetCache();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', _baseUrl);
  }

  Future<void> setToken(String? token) async {
    if (_token != token) {
      _authCacheScope++;
      _invalidateGetCache();
    }
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove('auth_token');
    } else {
      await prefs.setString('auth_token', token);
    }
  }

  Map<String, String> _headers({bool isMultipart = false}) {
    final map = <String, String>{
      'Accept': 'application/json',
    };
    if (!isMultipart) {
      map['Content-Type'] = 'application/json';
    }
    if (_token != null) {
      map['Authorization'] = 'Bearer $_token';
    }
    return map;
  }

  Uri _uri(String endpoint, [Map<String, dynamic>? queryParameters]) {
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    var full = '$_baseUrl$cleanEndpoint';
    if (queryParameters != null && queryParameters.isNotEmpty) {
      final query = queryParameters.entries
          .where((e) => e.value != null)
          .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}')
          .join('&');
      if (query.isNotEmpty) {
        full += '?$query';
      }
    }
    return Uri.parse(full);
  }

  // --- Timeout-wrapped HTTP helpers ---
  Future<http.Response> _get(
    Uri uri, {
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$_authCacheScope|$uri';
    try {
      final response = await _getResponseCache.getOrLoad(
        cacheKey,
        load: () => http.get(uri, headers: _headers()).timeout(_timeout),
        forceRefresh: forceRefresh,
        shouldCache: (res) =>
            res.statusCode == 200 &&
            res.bodyBytes.length <= _maxCachedResponseBytes,
      );
      if (response.statusCode >= 200 && response.statusCode < 500) {
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  void _invalidateGetCache() {
    _getResponseCache.clear();
  }

  Future<http.Response> _post(Uri uri, {Object? body}) async {
    try {
      final response = await http
          .post(uri, headers: _headers(), body: body)
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  Future<http.Response> _put(Uri uri, {Object? body}) async {
    try {
      final response = await http
          .put(uri, headers: _headers(), body: body)
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  Future<http.Response> _delete(Uri uri) async {
    try {
      final response = await http.delete(uri, headers: _headers()).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  // --- Auth ---
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _post(
      _uri(ApiConstants.login),
      body: jsonEncode({
        'email': email,
        'password': password,
        'device_name': 'flutter_bacco_app',
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      await setToken(data['token']);
      return data;
    }
    throw Exception(data['message'] ?? 'Login gagal.');
  }

  Future<void> logout() async {
    try {
      await _post(_uri(ApiConstants.logout));
    } catch (_) {}
    await setToken(null);
  }

  Future<Map<String, dynamic>> getMe({bool forceRefresh = false}) async {
    final response = await _get(
      _uri(ApiConstants.me),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['user'];
    }
    throw Exception(data['message'] ?? 'Gagal mengambil profil.');
  }

  /// Ping server to verify connectivity
  Future<bool> pingServer() async {
    try {
      final response = await http
          .get(_uri(ApiConstants.me), headers: _headers())
          .timeout(const Duration(seconds: 4));
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  /// Batch sync offline data (visits & orders)
  Future<Map<String, dynamic>> syncOfflineData(Map<String, dynamic> payload) async {
    final response = await _post(
      _uri('/sync/offline-data'),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _invalidateGetCache();
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal memproses sinkronisasi offline.');
  }

  // --- Stores ---
  Future<List<dynamic>> getStores({
    String? search,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _get(
        _uri(ApiConstants.stores, {'all': '1', 'search': search}),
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
      final response = await _get(
        _uri(ApiConstants.stores, {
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
      final request = http.MultipartRequest('POST', _uri(ApiConstants.stores));
      request.headers.addAll(_headers(isMultipart: true));
      storeData.forEach((key, value) {
        if (value != null) request.fields[key] = _multipartFieldValue(value);
      });
      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));
      final streamed = await request.send().timeout(_uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _invalidateGetCache();
        return data['store'];
      }
      throw Exception(data['message'] ?? 'Gagal menyimpan toko.');
    }
    final response = await _post(
      _uri(ApiConstants.stores),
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
    final uri = _uri('${ApiConstants.stores}/$storeId');
    if (photoFile != null) {
      // Use POST to the same update endpoint (supports multipart)
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_headers(isMultipart: true));
      storeData.forEach((key, value) {
        if (value != null) request.fields[key] = _multipartFieldValue(value);
      });
      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));
      final streamed = await request.send().timeout(_uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _invalidateGetCache();
        return data['store'];
      }
      throw Exception(data['message'] ?? 'Gagal memperbarui toko.');
    }
    final response = await _put(uri, body: jsonEncode(storeData));
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['store'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui toko.');
  }

  Future<void> deleteStore(int storeId) async {
    final response = await _delete(_uri('${ApiConstants.stores}/$storeId'));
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

  // --- Products ---
  Future<List<dynamic>> getProducts({
    String? search,
    bool inStock = false,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _get(
        _uri(ApiConstants.products, {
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
    final response = await _post(
      _uri(ApiConstants.products),
      body: jsonEncode(productData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['product'];
    }
    throw Exception(data['message'] ?? 'Gagal membuat produk.');
  }

  Future<Map<String, dynamic>> updateProduct(int productId, Map<String, dynamic> productData) async {
    final response = await _put(
      _uri(ApiConstants.product(productId)),
      body: jsonEncode(productData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['product'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui produk.');
  }

  Future<Map<String, dynamic>> scanProductBarcode(int productId, String barcode) async {
    final response = await _post(
      _uri(ApiConstants.scanBarcode(productId)),
      body: jsonEncode({'barcode': barcode}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal scan barcode.');
  }

  Future<Map<String, dynamic>> generateProductStock(int productId, int quantity, {String? prefix}) async {
    final response = await _post(
      _uri(ApiConstants.generateStock(productId)),
      body: jsonEncode({'quantity': quantity, 'prefix': prefix}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal generate barcode.');
  }

  // --- Store Visits ---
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

  /// Paginated Visits (for Infinite Scroll & Caching)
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
    final response = await _get(
      _uri(ApiConstants.visits, {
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
      final request = http.MultipartRequest('POST', _uri(ApiConstants.visits));
      request.headers.addAll(_headers(isMultipart: true));
      request.fields['store_id'] = storeId.toString();
      if (notes != null) request.fields['notes'] = notes;
      if (latitude != null) request.fields['latitude'] = latitude.toString();
      if (longitude != null) request.fields['longitude'] = longitude.toString();

      request.files.add(await http.MultipartFile.fromPath('photo', photoFile.path));

      final streamed = await request.send().timeout(_uploadTimeout);
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _invalidateGetCache();
        return data['visit'];
      }
      throw Exception(data['message'] ?? 'Gagal mencatat kunjungan.');
    } else {
      final response = await _post(
        _uri(ApiConstants.visits),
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

  // --- Orders & POS ---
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
    final response = await _get(
      _uri(ApiConstants.orders, {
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
    final response = await _post(
      _uri(ApiConstants.orders),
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
    final response = await _get(
      _uri(ApiConstants.orderReceipt(orderId)),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['receipt'];
    }
    throw Exception(data['message'] ?? 'Gagal memuat struk.');
  }

  // --- KPI & Reports ---
  Future<Map<String, dynamic>> getSalesKpi({bool forceRefresh = false}) async {
    final response = await _get(
      _uri(ApiConstants.salesMyTarget),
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
    final response = await _get(
      _uri(ApiConstants.adminRevenue, {'month': month, 'year': year}),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    }
    throw Exception(data['message'] ?? 'Gagal memuat laporan revenue.');
  }

  Future<void> saveTarget(Map<String, dynamic> targetData) async {
    final response = await _post(
      _uri(ApiConstants.adminTargets),
      body: jsonEncode(targetData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw Exception(data['message'] ?? 'Gagal menyimpan target.');
  }

  // --- Admin User Management ---
  Future<List<dynamic>> getAdminUsers({bool forceRefresh = false}) async {
    final response = await _get(
      _uri(ApiConstants.adminUsers),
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
    final response = await _get(
      _uri(ApiConstants.adminSalesUsers),
      forceRefresh: forceRefresh,
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data['data'] ?? [];
    }
    throw Exception(data['message'] ?? 'Gagal memuat daftar sales.');
  }

  Future<Map<String, dynamic>> createSalesUser(Map<String, dynamic> userData) async {
    final response = await _post(
      _uri(ApiConstants.adminUsers),
      body: jsonEncode(userData),
    );
    final dynamic data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _invalidateGetCache();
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
    final response = await _put(
      _uri('${ApiConstants.adminUsers}/$userId'),
      body: jsonEncode(userData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      _invalidateGetCache();
      return data['user'] ?? data;
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui user.');
  }

  Future<void> changeSalesPassword(int userId, String newPassword) async {
    await updateAdminUser(userId, {'password': newPassword});
  }

  // --- Visit Schedules & Route Planning ---
  Future<List<dynamic>> getSchedules({
    String? date,
    String? status,
    int? userId,
    bool forceRefresh = false,
  }) async {
    try {
      final response = await _get(
        _uri(ApiConstants.schedules, {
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
    final response = await _post(
      _uri(ApiConstants.schedules),
      body: jsonEncode(scheduleData),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedule'];
    }
    throw Exception(data['message'] ?? 'Gagal membuat jadwal.');
  }

  Future<List<dynamic>> bulkAssignSchedules(Map<String, dynamic> payload) async {
    final response = await _post(
      _uri(ApiConstants.adminBulkSchedules),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedules'] ?? [];
    }
    throw Exception(data['message'] ?? 'Gagal membuat jadwal rute bulk.');
  }

  Future<Map<String, dynamic>> updateSchedule(int scheduleId, Map<String, dynamic> payload) async {
    final response = await _put(
      _uri('${ApiConstants.schedules}/$scheduleId'),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data['schedule'];
    }
    throw Exception(data['message'] ?? 'Gagal memperbarui jadwal.');
  }

  Future<void> deleteSchedule(int scheduleId) async {
    final response = await _delete(_uri('${ApiConstants.schedules}/$scheduleId'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Gagal menghapus jadwal.');
    }
  }

  // --- Sales Inventory (Stok Bawaan Kanvas) ---

  /// GET /api/sales/inventory?date=YYYY-MM-DD
  Future<Map<String, dynamic>> getSalesInventory({String? date}) async {
    final response = await _get(
      _uri(ApiConstants.salesInventory, {'date': date}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal mengambil stok bawaan.');
  }

  /// POST /api/sales/inventory
  Future<Map<String, dynamic>> saveSalesInventory(Map<String, dynamic> payload) async {
    final response = await _post(
      _uri(ApiConstants.salesInventory),
      body: jsonEncode(payload),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data as Map<String, dynamic>;
    }
    throw Exception(data['message'] ?? 'Gagal menyimpan stok bawaan.');
  }

  /// GET /api/sales/inventory/products – returns carried stock for today's POS
  Future<Map<String, dynamic>> getSalesInventoryProducts() async {
    try {
      final response = await _get(
        _uri(ApiConstants.salesInventoryProducts),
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

  /// GET /api/sales/inventory/history?page=&per_page=&start_date=&end_date=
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
    final response = await _get(
      _uri(ApiConstants.salesInventoryHistory, {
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

  /// GET /api/admin/inventory?page=&per_page=&user_id=&date=&start_date=&end_date=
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
    final response = await _get(
      _uri(ApiConstants.adminInventory, {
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
