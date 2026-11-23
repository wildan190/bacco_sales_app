import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/store.dart';
import '../models/visit.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../services/offline_sync_service.dart';

class StoreProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Store> _stores = [];
  final Set<int> _localVisitedStoreIds = {};
  bool _isLoading = false;
  String? _errorMessage;

  // Numbered Pagination State
  int _currentStorePage = 1;
  int _lastStorePage = 1;
  int _totalStores = 0;
  int _storesPerPage = 20;
  String? _activeSearch;

  int get currentStorePage => _currentStorePage;
  int get lastStorePage => _lastStorePage;
  int get totalStores => _totalStores;
  int get storesPerPage => _storesPerPage;
  String? get activeSearch => _activeSearch;
  bool get hasPreviousStorePage => _currentStorePage > 1;
  bool get hasNextStorePage => _currentStorePage < _lastStorePage;

  List<StoreVisit> _visits = [];
  bool _isVisitsLoading = false;
  bool _isLoadingMoreVisits = false;
  bool _hasMoreVisits = false;
  int _currentVisitsPage = 1;
  String? _visitsErrorMessage;

  List<Store> get stores => _stores;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool isStoreCheckedIn(Store store) {
    return store.canPos || store.isCheckedInToday || _localVisitedStoreIds.contains(store.id);
  }

  List<StoreVisit> get visits => _visits;
  bool get isVisitsLoading => _isVisitsLoading;
  bool get isLoadingMoreVisits => _isLoadingMoreVisits;
  bool get hasMoreVisits => _hasMoreVisits;
  int get currentVisitsPage => _currentVisitsPage;
  String? get visitsErrorMessage => _visitsErrorMessage;

  Future<void> loadVisits({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage = 20,
    bool forceRefresh = false,
  }) async {
    _isVisitsLoading = true;
    _visitsErrorMessage = null;
    _currentVisitsPage = 1;
    notifyListeners();

    try {
      final res = await _apiService.getVisitsPaginated(
        storeId: storeId,
        userId: userId,
        date: date,
        search: search,
        hasPhoto: hasPhoto,
        perPage: perPage,
        page: 1,
        forceRefresh: forceRefresh,
      );
      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? 1;
      final lastPage = meta['last_page'] as int? ?? 1;

      _hasMoreVisits = currentPage < lastPage;
      _visits = rawList
          .map((item) => StoreVisit.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _visitsErrorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isVisitsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreVisits({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage = 20,
  }) async {
    if (_isLoadingMoreVisits || !_hasMoreVisits) return;

    _isLoadingMoreVisits = true;
    notifyListeners();

    try {
      final nextPage = _currentVisitsPage + 1;
      final res = await _apiService.getVisitsPaginated(
        storeId: storeId,
        userId: userId,
        date: date,
        search: search,
        hasPhoto: hasPhoto,
        perPage: perPage,
        page: nextPage,
      );
      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};
      final currentPage = meta['current_page'] as int? ?? nextPage;
      final lastPage = meta['last_page'] as int? ?? nextPage;

      _currentVisitsPage = currentPage;
      _hasMoreVisits = currentPage < lastPage;

      final moreItems = rawList
          .map((item) => StoreVisit.fromJson(item as Map<String, dynamic>))
          .toList();
      _visits.addAll(moreItems);
    } catch (e) {
      _visitsErrorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoadingMoreVisits = false;
      notifyListeners();
    }
  }

  Future<void> _syncLocalVisitedIds() async {
    final storage = LocalStorageService();
    for (final s in _stores) {
      if (await storage.isStoreVisitedToday(s.id)) {
        _localVisitedStoreIds.add(s.id);
      }
    }
  }

  Future<void> loadStores({
    String? search,
    int? page,
    int? perPage,
    bool forceRefresh = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    if (search != null) {
      _activeSearch = search;
    }
    final targetPage = page ?? (search != null ? 1 : _currentStorePage);
    final targetPerPage = perPage ?? _storesPerPage;
    _currentStorePage = targetPage;
    _storesPerPage = targetPerPage;
    notifyListeners();

    try {
      final res = await _apiService.getStoresPaginated(
        page: targetPage,
        perPage: targetPerPage,
        search: _activeSearch,
        forceRefresh: forceRefresh,
      );
      final rawList = res['data'] as List<dynamic>? ?? [];
      final meta = res['meta'] as Map<String, dynamic>? ?? {};

      _currentStorePage = meta['current_page'] as int? ?? targetPage;
      _lastStorePage = meta['last_page'] as int? ?? 1;
      _totalStores = meta['total'] as int? ?? rawList.length;
      _storesPerPage = meta['per_page'] as int? ?? targetPerPage;

      _stores = rawList.map((item) => Store.fromJson(item as Map<String, dynamic>)).toList();
      await _syncLocalVisitedIds();

      // Override visited status for locally visited stores
      _stores = _stores.map((s) {
        if (_localVisitedStoreIds.contains(s.id)) {
          return s.copyWith(
            isCheckedInToday: true,
            canPos: true,
            visitedLabel: s.visitedLabel ?? 'Toko telah dikunjungi hari ini',
          );
        }
        return s;
      }).toList();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> goToStorePage(int page) async {
    if (page < 1 || (page > _lastStorePage && _lastStorePage > 0)) return;
    if (page == _currentStorePage && !_isLoading) return;
    await loadStores(page: page);
  }

  Future<void> nextStorePage() async {
    if (hasNextStorePage) {
      await goToStorePage(_currentStorePage + 1);
    }
  }

  Future<void> previousStorePage() async {
    if (hasPreviousStorePage) {
      await goToStorePage(_currentStorePage - 1);
    }
  }

  Future<bool> createStore({
    required String name,
    String? ownerName,
    String? phone,
    required String address,
    double? latitude,
    double? longitude,
    String? notes,
    File? photoFile,
    int? assignedSalesId,
    bool? scheduleVisit,
    String? scheduledDate,
    bool? isDaily,
    int? scheduleDays,
    String? scheduleNotes,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final payload = <String, dynamic>{
        'name': name,
        'owner_name': ownerName,
        'phone': phone,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'notes': notes,
      };
      if (assignedSalesId != null) payload['assigned_sales_id'] = assignedSalesId;
      if (scheduleVisit != null) payload['schedule_visit'] = scheduleVisit;
      if (scheduledDate != null) payload['scheduled_date'] = scheduledDate;
      if (isDaily != null) payload['is_daily'] = isDaily;
      if (scheduleDays != null) payload['schedule_days'] = scheduleDays;
      if (scheduleNotes != null) payload['schedule_notes'] = scheduleNotes;

      await _apiService.createStore(payload, photoFile: photoFile);
      await loadStores();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateStore({
    required int storeId,
    required Map<String, dynamic> data,
    File? photoFile,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.updateStore(storeId, data, photoFile: photoFile);
      await loadStores();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteStore(int storeId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.deleteStore(storeId);
      await loadStores();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<StoreVisit?> recordStoreVisit({
    required int storeId,
    File? photoFile,
    String? photoBase64,
    String? notes,
    double? latitude,
    double? longitude,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    _localVisitedStoreIds.add(storeId);
    final idx = _stores.indexWhere((s) => s.id == storeId);
    if (idx != -1) {
      _stores[idx] = _stores[idx].copyWith(
        isCheckedInToday: true,
        canPos: true,
        visitedLabel: 'Toko telah dikunjungi hari ini',
      );
    }

    try {
      final res = await _apiService.recordVisit(
        storeId: storeId,
        photoFile: photoFile,
        photoBase64: photoBase64,
        notes: notes,
        latitude: latitude,
        longitude: longitude,
      );
      final visit = StoreVisit.fromJson(res);
      await LocalStorageService().markStoreVisitedToday(storeId);
      // Refresh stores with forceRefresh: true so fresh data is loaded
      await loadStores(forceRefresh: true);
      return visit;
    } catch (e) {
      // Offline fallback: queue visit locally & mark visited
      try {
        final clientUuid = 'visit_${DateTime.now().millisecondsSinceEpoch}_$storeId';
        final nowStr = DateTime.now().toIso8601String().replaceAll('T', ' ').substring(0, 19);
        String? base64Photo = photoBase64;
        if (photoFile != null && photoFile.existsSync()) {
          try {
            base64Photo = base64Encode(photoFile.readAsBytesSync());
          } catch (_) {}
        }

        final offlineVisitMap = {
          'client_uuid': clientUuid,
          'store_id': storeId,
          'notes': notes,
          'photo_base64': base64Photo,
          'latitude': latitude,
          'longitude': longitude,
          'visited_at': nowStr,
        };

        await LocalStorageService().enqueueVisit(offlineVisitMap);
        OfflineSyncService().markOffline();

        final offlineVisit = StoreVisit(
          id: 0,
          userId: 0,
          storeId: storeId,
          visitedAt: DateTime.now().toIso8601String(),
          notes: notes,
          latitude: latitude,
          longitude: longitude,
          salesName: 'Sales (Offline)',
        );

        _isLoading = false;
        notifyListeners();
        return offlineVisit;
      } catch (queueError) {
        _errorMessage = queueError.toString().replaceAll('Exception: ', '');
        _isLoading = false;
        notifyListeners();
        return null;
      }
    }
  }
}
