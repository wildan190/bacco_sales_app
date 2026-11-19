import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/visit_schedule.dart';
import '../services/api_service.dart';
import '../services/routes_service.dart';

class ScheduleProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  final RoutesService _routesService = RoutesService();

  List<VisitSchedule> _schedules = [];
  bool _isLoading = false;
  String? _errorMessage;

  Position? _currentPosition;
  VisitSchedule? _selectedSchedule;
  RouteResult? _currentRoute;
  bool _isLoadingRoute = false;

  List<VisitSchedule> get schedules => _schedules;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Position? get currentPosition => _currentPosition;
  VisitSchedule? get selectedSchedule => _selectedSchedule;
  RouteResult? get currentRoute => _currentRoute;
  bool get isLoadingRoute => _isLoadingRoute;

  int get completedCount => _schedules.where((s) => s.isCompleted).length;
  int get totalCount => _schedules.length;
  double get progressPercentage =>
      totalCount > 0 ? (completedCount / totalCount) * 100 : 0.0;

  Future<void> loadSchedules({
    String? date,
    bool forceRefresh = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Fetch GPS position in background
      _currentPosition = await _routesService.getCurrentLocation();

      // 2. Load schedules from API
      final raw = await _apiService.getSchedules(
        date: date,
        forceRefresh: forceRefresh,
      );
      _schedules = raw.map((item) => VisitSchedule.fromJson(item)).toList();

      // 3. Compute distance from current GPS location to each store
      if (_currentPosition != null) {
        for (final schedule in _schedules) {
          if (schedule.storeLatitude != null && schedule.storeLongitude != null) {
            schedule.distanceMeters = _routesService.distanceBetween(
              _currentPosition!.latitude,
              _currentPosition!.longitude,
              schedule.storeLatitude!,
              schedule.storeLongitude!,
            );
          }
        }
      }

      // Default select the first pending schedule
      if (_schedules.isNotEmpty) {
        _selectedSchedule = _schedules.firstWhere(
          (s) => !s.isCompleted,
          orElse: () => _schedules.first,
        );
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectSchedule(VisitSchedule schedule) {
    _selectedSchedule = schedule;
    notifyListeners();
  }

  /// Compute driving route from sales current GPS position to the selected store
  Future<RouteResult?> computeRouteToStore(VisitSchedule schedule) async {
    if (schedule.storeLatitude == null || schedule.storeLongitude == null) {
      return null;
    }

    _isLoadingRoute = true;
    notifyListeners();

    // Ensure we have current GPS position
    _currentPosition ??= await _routesService.getCurrentLocation();

    // Fallback coordinate if GPS is not available (e.g. Yogyakarta default)
    final origin = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : const LatLng(-7.7956, 110.3695);

    final destination = LatLng(schedule.storeLatitude!, schedule.storeLongitude!);

    final route = await _routesService.computeRoute(
      origin: origin,
      destination: destination,
    );

    _currentRoute = route;
    _isLoadingRoute = false;
    notifyListeners();
    return route;
  }

  /// Bulk assign stores to a sales rep (Admin feature)
  Future<bool> bulkAssign({
    required int userId,
    required String scheduledDate,
    required List<int> storeIds,
    String? notes,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.bulkAssignSchedules({
        'user_id': userId,
        'scheduled_date': scheduledDate,
        'store_ids': storeIds,
        'notes': notes,
      });
      await loadSchedules(date: scheduledDate);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Mark schedule status (completed / pending / cancelled)
  Future<bool> updateStatus(int scheduleId, String status) async {
    try {
      await _apiService.updateSchedule(scheduleId, {'status': status});
      final idx = _schedules.indexWhere((s) => s.id == scheduleId);
      if (idx != -1) {
        await loadSchedules();
      }
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
