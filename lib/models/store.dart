class Store {
  final int id;
  final String name;
  final String? ownerName;
  final String? phone;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? notes;
  final String? photoUrl;
  final int? assignedSalesId;
  final String? assignedSalesName;
  final String? scheduleFrequency;
  final bool isActive;
  final String? visitedLabel;
  final bool isVisited;
  final bool isCheckedInToday;
  final bool canPos;
  final Map<String, dynamic>? lastVisit;

  Store({
    required this.id,
    required this.name,
    this.ownerName,
    this.phone,
    required this.address,
    this.latitude,
    this.longitude,
    this.notes,
    this.photoUrl,
    this.assignedSalesId,
    this.assignedSalesName,
    this.scheduleFrequency,
    this.isActive = true,
    this.visitedLabel,
    this.isVisited = false,
    this.isCheckedInToday = false,
    this.canPos = false,
    this.lastVisit,
  });

  factory Store.fromJson(Map<String, dynamic> json) {
    return Store(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      name: json['name'] ?? '',
      ownerName: json['owner_name'],
      phone: json['phone'],
      address: json['address'] ?? '',
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      notes: json['notes'],
      photoUrl: json['photo_url'] as String?,
      assignedSalesId: json['assigned_sales_id'] != null ? int.tryParse(json['assigned_sales_id'].toString()) : null,
      assignedSalesName: json['assigned_sales_name'] as String?,
      scheduleFrequency: json['schedule_frequency'] as String?,
      isActive: json['is_active'] == true || json['is_active'] == 1,
      visitedLabel: json['visited_label'],
      isVisited: json['is_visited'] == true,
      isCheckedInToday: json['is_checked_in_today'] == true,
      canPos: json['can_pos'] == true,
      lastVisit: json['last_visit'] is Map<String, dynamic> ? json['last_visit'] : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'owner_name': ownerName,
      'phone': phone,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'notes': notes,
      'is_active': isActive,
      'is_checked_in_today': isCheckedInToday,
      'can_pos': canPos,
    };
  }

  Store copyWith({
    int? id,
    String? name,
    String? ownerName,
    String? phone,
    String? address,
    double? latitude,
    double? longitude,
    String? notes,
    String? photoUrl,
    int? assignedSalesId,
    String? assignedSalesName,
    String? scheduleFrequency,
    bool? isActive,
    String? visitedLabel,
    bool? isVisited,
    bool? isCheckedInToday,
    bool? canPos,
    Map<String, dynamic>? lastVisit,
  }) {
    return Store(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      notes: notes ?? this.notes,
      photoUrl: photoUrl ?? this.photoUrl,
      assignedSalesId: assignedSalesId ?? this.assignedSalesId,
      assignedSalesName: assignedSalesName ?? this.assignedSalesName,
      scheduleFrequency: scheduleFrequency ?? this.scheduleFrequency,
      isActive: isActive ?? this.isActive,
      visitedLabel: visitedLabel ?? this.visitedLabel,
      isVisited: isVisited ?? this.isVisited,
      isCheckedInToday: isCheckedInToday ?? this.isCheckedInToday,
      canPos: canPos ?? this.canPos,
      lastVisit: lastVisit ?? this.lastVisit,
    );
  }
}
