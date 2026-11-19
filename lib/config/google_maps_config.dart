class GoogleMapsConfig {
  static const String apiKey = 'AIzaSyDjuJ1AoQF2MXiQuGvEWQELNtaVL4eH0zc';
  static const String routesApiKey = 'AIzaSyBqZKYWW1bIeQS_p8DhDYBHSL8iosMwJuY';

  // Default initial camera position (Yogyakarta center)
  static const double defaultLat = -7.7956;
  static const double defaultLng = 110.3695;
  static const double defaultZoom = 15.0;

  static String getStaticMapUrl({
    required double lat,
    required double lng,
    int width = 600,
    int height = 300,
    int zoom = 15,
  }) {
    return 'https://maps.googleapis.com/maps/api/staticmap'
        '?center=$lat,$lng'
        '&zoom=$zoom'
        '&size=${width}x$height'
        '&markers=color:red%7C$lat,$lng'
        '&key=$apiKey';
  }
}
