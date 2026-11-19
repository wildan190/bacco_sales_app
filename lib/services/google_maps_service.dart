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

class GoogleMapsService {
  static final GoogleMapsService _instance = GoogleMapsService._internal();
  factory GoogleMapsService() => _instance;
  GoogleMapsService._internal();

  Future<String> reverseGeocode(double lat, double lng) async {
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

  Future<List<GoogleMapLocationResult>> searchPlaces(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.length < 2) return [];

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

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const GoogleMapsServiceException(
        'Permintaan Google Maps melewati batas waktu.',
      );
    } on http.ClientException {
      throw const GoogleMapsServiceException(
        'Tidak dapat terhubung ke layanan Google Maps.',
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
