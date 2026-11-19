import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../config/google_maps_config.dart';

class RouteResult {
  final List<LatLng> polylinePoints;
  final int distanceMeters;
  final int durationSeconds;
  final String formattedDistance;
  final String formattedDuration;
  final String? summary;

  RouteResult({
    required this.polylinePoints,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.formattedDistance,
    required this.formattedDuration,
    this.summary,
  });
}

class RoutesService {
  static final RoutesService _instance = RoutesService._internal();
  factory RoutesService() => _instance;
  RoutesService._internal();

  /// Determine the current GPS position of the sales device.
  Future<Position?> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (e) {
      debugPrint('Geolocator error: $e');
      return await Geolocator.getLastKnownPosition();
    }
  }

  /// Compute distance in meters between two lat/lng coordinates
  double distanceBetween(double startLat, double startLng, double endLat, double endLng) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  /// Compute optimized route using Google Routes API
  Future<RouteResult?> computeRoute({
    required LatLng origin,
    required LatLng destination,
    List<LatLng>? intermediates,
    String travelMode = 'TWO_WHEELER', // TWO_WHEELER for sales motorbikes in Indonesia, or DRIVE
  }) async {
    final apiKey = GoogleMapsConfig.routesApiKey;
    final url = Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes');

    final Map<String, dynamic> body = {
      'origin': {
        'location': {
          'latLng': {
            'latitude': origin.latitude,
            'longitude': origin.longitude,
          },
        },
      },
      'destination': {
        'location': {
          'latLng': {
            'latitude': destination.latitude,
            'longitude': destination.longitude,
          },
        },
      },
      'travelMode': travelMode,
      'routingPreference': 'TRAFFIC_AWARE',
      'computeAlternativeRoutes': false,
    };

    if (intermediates != null && intermediates.isNotEmpty) {
      body['intermediates'] = intermediates.map((pt) => {
        'location': {
          'latLng': {
            'latitude': pt.latitude,
            'longitude': pt.longitude,
          },
        },
      }).toList();
    }

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': apiKey,
          'X-Goog-FieldMask':
              'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline,routes.description',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final routes = data['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final route = routes.first;
          final int distanceMeters = (route['distanceMeters'] ?? 0) as int;

          // Duration format from Routes API is like "540s"
          final String rawDuration = (route['duration'] ?? '0s').toString();
          final int durationSec = int.tryParse(rawDuration.replaceAll('s', '')) ?? 0;

          final encoded = route['polyline']?['encodedPolyline'] as String?;
          final points = encoded != null ? decodePolyline(encoded) : <LatLng>[origin, destination];

          return RouteResult(
            polylinePoints: points,
            distanceMeters: distanceMeters,
            durationSeconds: durationSec,
            formattedDistance: formatDistance(distanceMeters),
            formattedDuration: formatDuration(durationSec),
            summary: route['description'] as String?,
          );
        }
      } else {
        debugPrint('Routes API error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Failed to call Routes API: $e. Falling back to directions API.');
    }

    // Fallback to Directions API if Routes API fails or quota exceeded
    return await _fallbackDirections(origin, destination);
  }

  Future<RouteResult?> _fallbackDirections(LatLng origin, LatLng destination) async {
    final apiKey = GoogleMapsConfig.apiKey;
    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=${origin.latitude},${origin.longitude}'
      '&destination=${destination.latitude},${destination.longitude}'
      '&mode=driving'
      '&key=$apiKey',
    );

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'OK' && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final leg = route['legs'][0];
          final distanceMeters = leg['distance']['value'] as int;
          final durationSec = leg['duration']['value'] as int;
          final points = decodePolyline(route['overview_polyline']['points']);

          return RouteResult(
            polylinePoints: points,
            distanceMeters: distanceMeters,
            durationSeconds: durationSec,
            formattedDistance: leg['distance']['text'],
            formattedDuration: leg['duration']['text'],
            summary: route['summary'],
          );
        }
      }
    } catch (_) {}

    // Ultimate offline fallback: straight line
    final dist = distanceBetween(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    ).toInt();
    return RouteResult(
      polylinePoints: [origin, destination],
      distanceMeters: dist,
      durationSeconds: (dist / 8.33).round(), // ~30 km/h estimate
      formattedDistance: formatDistance(dist),
      formattedDuration: formatDuration((dist / 8.33).round()),
    );
  }

  String formatDistance(int meters) {
    if (meters < 1000) {
      return '$meters m';
    }
    final km = meters / 1000.0;
    return '${km.toStringAsFixed(1)} km';
  }

  String formatDuration(int seconds) {
    if (seconds < 60) {
      return '1 mnt';
    }
    final mins = (seconds / 60).round();
    if (mins < 60) {
      return '$mins mnt';
    }
    final hours = mins ~/ 60;
    final remainingMins = mins % 60;
    if (remainingMins == 0) {
      return '$hours jam';
    }
    return '$hours jam $remainingMins mnt';
  }

  /// Pure Dart polyline decoding algorithm (Google Encoded Polyline Algorithm)
  List<LatLng> decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return points;
  }
}
