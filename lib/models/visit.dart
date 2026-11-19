import '../services/api_service.dart';

class StoreVisit {
  final int id;
  final int userId;
  final String? salesName;
  final String? salesPhone;
  final int storeId;
  final String? storeName;
  final String? storeAddress;
  final String? visitedAt;
  final String? visitedAtFormatted;
  final String? photoUrl;
  final String? notes;
  final double? latitude;
  final double? longitude;

  StoreVisit({
    required this.id,
    required this.userId,
    this.salesName,
    this.salesPhone,
    required this.storeId,
    this.storeName,
    this.storeAddress,
    this.visitedAt,
    this.visitedAtFormatted,
    this.photoUrl,
    this.notes,
    this.latitude,
    this.longitude,
  });

  factory StoreVisit.fromJson(Map<String, dynamic> json) {
    String? storeName = json['store_name'];
    String? storeAddress = json['store_address'];
    if (json['store'] is Map) {
      final storeMap = json['store'] as Map;
      storeName ??= storeMap['name'];
      storeAddress ??= storeMap['address'];
    }

    return StoreVisit(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      userId: json['user_id'] is int ? json['user_id'] : int.parse(json['user_id'].toString()),
      salesName: json['sales_name'],
      salesPhone: json['sales_phone'],
      storeId: json['store_id'] is int ? json['store_id'] : int.parse(json['store_id'].toString()),
      storeName: storeName,
      storeAddress: storeAddress,
      visitedAt: json['visited_at'],
      visitedAtFormatted: json['visited_at_formatted'],
      photoUrl: json['photo_url'],
      notes: json['notes'],
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
    );
  }

  bool get hasCoordinates => latitude != null && longitude != null;

  String? get resolvedPhotoUrl {
    if (photoUrl == null || photoUrl!.trim().isEmpty) return null;
    final trimmed = photoUrl!.trim();

    final apiBase = ApiService().baseUrl;
    final apiUri = Uri.tryParse(apiBase);
    final apiOrigin = apiUri != null
        ? '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}'
        : 'http://127.0.0.1:8000';

    final photoUri = Uri.tryParse(trimmed);

    // 1. If photo host is loopback, emulator IP (10.0.2.2), 0.0.0.0, or empty
    if (photoUri != null &&
        (photoUri.host == 'localhost' ||
            photoUri.host == '127.0.0.1' ||
            photoUri.host == '10.0.2.2' ||
            photoUri.host == '0.0.0.0' ||
            photoUri.host.isEmpty)) {
      final path = photoUri.path.startsWith('/') ? photoUri.path : '/${photoUri.path}';
      final cleanPath = path.startsWith('/storage/') ? path : '/storage$path';
      return '$apiOrigin$cleanPath';
    }

    // 2. If photo URL contains local storage path (/storage/visits/) but with mismatched IP/host
    if (photoUri != null && photoUri.path.contains('/storage/visits/')) {
      return '$apiOrigin${photoUri.path}';
    }

    // 3. If relative URL starting with /
    if (trimmed.startsWith('/')) {
      final clean = trimmed.startsWith('/storage/') ? trimmed : '/storage$trimmed';
      return '$apiOrigin$clean';
    }

    // 4. If bare relative path (e.g. "visits/abc.jpg" or "storage/visits/abc.jpg")
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      final cleanPath = trimmed.startsWith('storage/') ? trimmed : 'storage/$trimmed';
      return '$apiOrigin/$cleanPath';
    }

    return trimmed;
  }

  String get formattedDateTime {
    if (visitedAtFormatted != null && visitedAtFormatted!.isNotEmpty) {
      return '$visitedAtFormatted WIB';
    }
    if (visitedAt == null) return '-';
    try {
      final dt = DateTime.parse(visitedAt!).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      const monthNames = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
      ];
      final month = monthNames[dt.month - 1];
      final year = dt.year;
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day $month $year, $hour:$minute WIB';
    } catch (_) {
      return visitedAt!;
    }
  }

  String get formattedDate {
    if (visitedAt == null) return '-';
    try {
      final dt = DateTime.parse(visitedAt!).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      const monthNames = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
      ];
      final month = monthNames[dt.month - 1];
      final year = dt.year;
      return '$day $month $year';
    } catch (_) {
      return visitedAt!;
    }
  }

  String get formattedTime {
    if (visitedAt == null) return '';
    try {
      final dt = DateTime.parse(visitedAt!).toLocal();
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$hour:$minute WIB';
    } catch (_) {
      return '';
    }
  }
}
