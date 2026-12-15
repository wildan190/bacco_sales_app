import 'package:flutter/foundation.dart' show kDebugMode, kReleaseMode;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api_constants.dart';
import '../expiring_memory_cache.dart';
import '../offline_sync_service.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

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
  static const Duration uploadTimeout = Duration(seconds: 90);
  static const Duration _getCacheTtl = Duration(seconds: 30);
  static const int _maxCachedGetResponses = 24;
  static const int _maxCachedResponseBytes = 256 * 1024;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    final savedBaseUrl = prefs.getString('api_base_url');

    if (kReleaseMode || !kDebugMode) {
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
      invalidateGetCache();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', _baseUrl);
  }

  Future<void> setToken(String? token) async {
    if (_token != token) {
      _authCacheScope++;
      invalidateGetCache();
    }
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove('auth_token');
    } else {
      await prefs.setString('auth_token', token);
    }
  }

  Map<String, String> headers({bool isMultipart = false}) {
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

  Uri uri(String endpoint, [Map<String, dynamic>? queryParameters]) {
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

  void invalidateGetCache() {
    _getResponseCache.clear();
  }

  Future<http.Response> get(
    Uri uri, {
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$_authCacheScope|$uri';
    try {
      final response = await _getResponseCache.getOrLoad(
        cacheKey,
        load: () => http.get(uri, headers: headers()).timeout(_timeout),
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

  Future<http.Response> post(Uri uri, {Object? body}) async {
    try {
      final response = await http
          .post(uri, headers: headers(), body: body)
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  Future<http.Response> put(Uri uri, {Object? body}) async {
    try {
      final response = await http
          .put(uri, headers: headers(), body: body)
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }

  Future<http.Response> delete(Uri uri) async {
    try {
      final response = await http.delete(uri, headers: headers()).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        invalidateGetCache();
        OfflineSyncService().markOnline();
      }
      return response;
    } catch (e) {
      OfflineSyncService().markOffline();
      rethrow;
    }
  }
}
