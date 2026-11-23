import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/google_maps_config.dart';

class GoogleMapLocationResult {
  final double latitude;
  final double longitude;
  final String formattedAddress;

  GoogleMapLocationResult({
    required this.latitude,
    required this.longitude,
    required this.formattedAddress,
  });
}

class GoogleMapsServiceException implements Exception {
  final String message;

  const GoogleMapsServiceException(this.message);

  @override
  String toString() => message;
}

/// Layanan pencarian alamat.
///
/// Google Maps dipakai sebagai sumber utama. Bila Google gagal (misalnya
/// project belum mengaktifkan billing) atau tidak menemukan hasil, permintaan
/// otomatis jatuh ke OpenStreetMap (Nominatim) yang gratis tanpa API key.
class GoogleMapsService {
  static final GoogleMapsService _instance = GoogleMapsService._internal();
  factory GoogleMapsService() => _instance;
  GoogleMapsService._internal();

  static const String _nominatimHost = 'nominatim.openstreetmap.org';

  // Kebijakan Nominatim mewajibkan User-Agent yang menjelaskan aplikasi pemanggil.
  static const Map<String, String> _nominatimHeaders = {
    'User-Agent':
        'BaccoKanvas/1.0 (Flutter; https://api-bacco.phoenixtech.web.id)',
    'Accept': 'application/json',
    'Accept-Language': 'id',
  };

  static const Duration _timeout = Duration(seconds: 8);

  /// Nominatim membatasi maksimal 1 permintaan per detik, jadi panggilan
  /// diserialisasi dan diberi jeda agar tidak diblokir.
  Future<void> _nominatimQueue = Future<void>.value();

  /// Reverse geocoding: Google dulu, fallback ke OpenStreetMap.
  Future<String> reverseGeocode(double lat, double lng) {
    return _withFallback(
      primary: () => _reverseGeocodeGoogle(lat, lng),
      fallback: () => _reverseGeocodeNominatim(lat, lng),
      isEmpty: (address) => address.isEmpty,
    );
  }

  /// Pencarian tempat: Google dulu, fallback ke OpenStreetMap.
  Future<List<GoogleMapLocationResult>> searchPlaces(String query) {
    final normalizedQuery = query.trim();
    if (normalizedQuery.length < 2) {
      return Future.value(const <GoogleMapLocationResult>[]);
    }
    return _withFallback(
      primary: () => _searchPlacesGoogle(normalizedQuery),
      fallback: () => _searchPlacesNominatim(normalizedQuery),
      isEmpty: (results) => results.isEmpty,
    );
  }

  // --- Google ---

  Future<String> _reverseGeocodeGoogle(double lat, double lng) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'latlng': '$lat,$lng',
      'language': 'id',
      'key': GoogleMapsConfig.routesApiKey,
    });
    final response = await _send(() => http.get(uri));
    final data = _decodeResponse(response, 'Reverse geocoding');
    final status = data['status'];
    if (status == 'ZERO_RESULTS') return '';
    if (status != 'OK') {
      throw GoogleMapsServiceException(
        _errorMessage(data, 'Alamat tidak dapat ditemukan.'),
      );
    }

    final results = data['results'];
    if (results is! List || results.isEmpty) return '';
    final first = results.first;
    if (first is! Map<String, dynamic>) return '';
    return first['formatted_address'] is String
        ? first['formatted_address'] as String
        : '';
  }

  Future<List<GoogleMapLocationResult>> _searchPlacesGoogle(
    String normalizedQuery,
  ) async {
    final uri = Uri.https('places.googleapis.com', '/v1/places:searchText');
    final response = await _send(
      () => http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': GoogleMapsConfig.routesApiKey,
          'X-Goog-FieldMask':
              'places.displayName,places.formattedAddress,places.location',
        },
        body: jsonEncode({
          'textQuery': normalizedQuery,
          'languageCode': 'id',
          'regionCode': 'ID',
          'maxResultCount': 6,
        }),
      ),
    );
    final data = _decodeResponse(response, 'Places search');
    final places = data['places'];
    if (places == null) return [];
    if (places is! List) {
      throw const GoogleMapsServiceException(
        'Respons pencarian Google Places tidak valid.',
      );
    }

    final results = <GoogleMapLocationResult>[];
    for (final place in places) {
      if (place is! Map<String, dynamic>) continue;
      final location = place['location'];
      if (location is! Map<String, dynamic>) continue;
      final latitude = location['latitude'];
      final longitude = location['longitude'];
      if (latitude is! num || longitude is! num) continue;

      final formattedAddress = place['formattedAddress'];
      final displayName = place['displayName'];
      final address = formattedAddress is String
          ? formattedAddress
          : displayName is Map<String, dynamic> && displayName['text'] is String
          ? displayName['text'] as String
          : '';
      if (address.isEmpty) continue;

      results.add(
        GoogleMapLocationResult(
          latitude: latitude.toDouble(),
          longitude: longitude.toDouble(),
          formattedAddress: address,
        ),
      );
    }
    return results;
  }

  // --- OpenStreetMap (Nominatim) ---

  Future<String> _reverseGeocodeNominatim(double lat, double lng) async {
    final uri = Uri.https(_nominatimHost, '/reverse', {
      'format': 'jsonv2',
      'lat': lat.toString(),
      'lon': lng.toString(),
      'zoom': '18',
      'addressdetails': '1',
    });
    final decoded = await _nominatimGet(uri);
    if (decoded is! Map<String, dynamic>) {
      throw const GoogleMapsServiceException(
        'Respons OpenStreetMap tidak valid.',
      );
    }
    if (decoded['error'] != null) return '';
    final displayName = decoded['display_name'];
    return displayName is String ? displayName : '';
  }

  Future<List<GoogleMapLocationResult>> _searchPlacesNominatim(
    String normalizedQuery,
  ) async {
    final uri = Uri.https(_nominatimHost, '/search', {
      'format': 'jsonv2',
      'q': normalizedQuery,
      'limit': '6',
      'addressdetails': '1',
      'countrycodes': 'id',
    });
    final decoded = await _nominatimGet(uri);
    if (decoded is! List) {
      throw const GoogleMapsServiceException(
        'Respons OpenStreetMap tidak valid.',
      );
    }

    final results = <GoogleMapLocationResult>[];
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) continue;
      final latitude = double.tryParse(item['lat']?.toString() ?? '');
      final longitude = double.tryParse(item['lon']?.toString() ?? '');
      final displayName = item['display_name'];
      if (latitude == null || longitude == null) continue;
      if (displayName is! String || displayName.isEmpty) continue;

      results.add(
        GoogleMapLocationResult(
          latitude: latitude,
          longitude: longitude,
          formattedAddress: displayName,
        ),
      );
    }
    return results;
  }

  Future<Object?> _nominatimGet(Uri uri) async {
    final response = await _withNominatimThrottle(
      () => _send(() => http.get(uri, headers: _nominatimHeaders)),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GoogleMapsServiceException(
        'Layanan alamat OpenStreetMap gagal (${response.statusCode}). '
        'Coba lagi sesaat.',
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw const GoogleMapsServiceException(
        'Respons OpenStreetMap tidak valid.',
      );
    }
  }

  // --- Helper ---

  /// Jalankan [primary]; bila gagal atau hasilnya kosong, jalankan [fallback].
  /// Bila keduanya gagal, pesan error keduanya digabung agar penyebabnya jelas.
  Future<T> _withFallback<T>({
    required Future<T> Function() primary,
    required Future<T> Function() fallback,
    required bool Function(T) isEmpty,
  }) async {
    GoogleMapsServiceException? primaryError;
    try {
      final result = await primary();
      if (!isEmpty(result)) return result;
    } on GoogleMapsServiceException catch (error) {
      primaryError = error;
    }

    try {
      return await fallback();
    } on GoogleMapsServiceException catch (fallbackError) {
      if (primaryError == null) rethrow;
      throw GoogleMapsServiceException(
        '${primaryError.message} | OpenStreetMap: ${fallbackError.message}',
      );
    }
  }

  Future<T> _withNominatimThrottle<T>(Future<T> Function() request) {
    final result = _nominatimQueue.then((_) => request());
    _nominatimQueue = result
        .then<void>((_) {}, onError: (_) {})
        .then((_) => Future<void>.delayed(const Duration(milliseconds: 1100)));
    return result;
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const GoogleMapsServiceException(
        'Permintaan layanan alamat melewati batas waktu.',
      );
    } on http.ClientException {
      throw const GoogleMapsServiceException(
        'Tidak dapat terhubung ke layanan alamat.',
      );
    }
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response,
    String operation,
  ) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw GoogleMapsServiceException(
        'Respons $operation dari Google Maps tidak valid.',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw GoogleMapsServiceException(
        'Respons $operation dari Google Maps tidak valid.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GoogleMapsServiceException(
        _errorMessage(decoded, '$operation gagal (${response.statusCode}).'),
      );
    }
    return decoded;
  }

  String _errorMessage(Map<String, dynamic> data, String fallback) {
    final error = data['error'];
    if (error is Map<String, dynamic> && error['message'] is String) {
      return error['message'] as String;
    }
    final errorMessage = data['error_message'];
    if (errorMessage is String) return errorMessage;
    final status = data['status'];
    if (status is String) return '$fallback ($status)';
    return fallback;
  }
}
