class VisitSchedule {
  final int id;
  final int userId;
  final String? userName;
  final int storeId;
  final String storeName;
  final String storeAddress;
  final double? storeLatitude;
  final double? storeLongitude;
  final String? storePhone;
  final String scheduledDate;
  final int sequence;
  final String status;
  final bool isCompleted;
  final String? notes;
  final String? completedAt;

  // Runtime GPS distance (meters) computed against current device position
  double? distanceMeters;

  VisitSchedule({
    required this.id,
    required this.userId,
    this.userName,
    required this.storeId,
    required this.storeName,
    required this.storeAddress,
    this.storeLatitude,
    this.storeLongitude,
    this.storePhone,
    required this.scheduledDate,
    required this.sequence,
    required this.status,
    required this.isCompleted,
    this.notes,
    this.completedAt,
    this.distanceMeters,
  });

  factory VisitSchedule.fromJson(Map<String, dynamic> json) {
    return VisitSchedule(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      userId: json['user_id'] is int
          ? json['user_id'] as int
          : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      userName: json['user_name'] as String?,
      storeId: json['store_id'] is int
          ? json['store_id'] as int
          : int.tryParse(json['store_id']?.toString() ?? '0') ?? 0,
      storeName: (json['store_name'] ?? 'Toko') as String,
      storeAddress: (json['store_address'] ?? '') as String,
      storeLatitude: json['store_latitude'] != null
          ? double.tryParse(json['store_latitude'].toString())
          : null,
      storeLongitude: json['store_longitude'] != null
          ? double.tryParse(json['store_longitude'].toString())
          : null,
      storePhone: json['store_phone'] as String?,
      scheduledDate: (json['scheduled_date'] ?? '') as String,
      sequence: json['sequence'] is int
          ? json['sequence'] as int
          : int.tryParse(json['sequence']?.toString() ?? '1') ?? 1,
      status: (json['status'] ?? 'pending') as String,
      isCompleted: json['is_completed'] == true || json['status'] == 'completed',
      notes: json['notes'] as String?,
      completedAt: json['completed_at'] as String?,
    );
  }

  String get distanceFormatted {
    if (distanceMeters == null) return '';
    if (distanceMeters! < 1000) {
      return '${distanceMeters!.toStringAsFixed(0)} m';
    }
    final km = distanceMeters! / 1000;
    return '${km.toStringAsFixed(1)} km';
  }
}
