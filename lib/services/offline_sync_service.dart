import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api_service.dart';
import 'local_storage_service.dart';

class OfflineSyncService extends ChangeNotifier {
  static final OfflineSyncService _instance = OfflineSyncService._internal();
  factory OfflineSyncService() => _instance;
  OfflineSyncService._internal();

  final LocalStorageService _storage = LocalStorageService();
  final ApiService _apiService = ApiService();

  bool _isOnline = true;
  bool _isSyncing = false;
  int _pendingCount = 0;
  String? _syncMessage;
  Timer? _connectivityTimer;

  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  int get pendingCount => _pendingCount;
  String? get syncMessage => _syncMessage;

  void init() {
    _refreshPendingCount();
    _startConnectivityMonitoring();
  }

  void disposeService() {
    _connectivityTimer?.cancel();
  }

  void _startConnectivityMonitoring() {
    _connectivityTimer?.cancel();
    _connectivityTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      checkConnectivity();
    });
  }

  Future<bool> checkConnectivity() async {
    try {
      final online = await _apiService.pingServer();
      if (_isOnline != online) {
        _isOnline = online;
        notifyListeners();
      }
      if (_isOnline && _pendingCount > 0 && !_isSyncing) {
        syncPendingData();
      }
      return _isOnline;
    } catch (_) {
      if (_isOnline) {
        _isOnline = false;
        notifyListeners();
      }
      return false;
    }
  }

  void markOffline() {
    if (_isOnline) {
      _isOnline = false;
      notifyListeners();
    }
  }

  void markOnline() {
    if (!_isOnline) {
      _isOnline = true;
      notifyListeners();
      if (_pendingCount > 0 && !_isSyncing) {
        syncPendingData();
      }
    }
  }

  Future<void> _refreshPendingCount() async {
    _pendingCount = await _storage.getPendingQueueCount();
    notifyListeners();
  }

  Future<void> syncPendingData() async {
    if (_isSyncing) return;

    final visitsQueue = await _storage.getVisitsQueue();
    final ordersQueue = await _storage.getOrdersQueue();

    if (visitsQueue.isEmpty && ordersQueue.isEmpty) {
      _pendingCount = 0;
      notifyListeners();
      return;
    }

    _isSyncing = true;
    _syncMessage = 'Menyingkronkan data offline (${visitsQueue.length + ordersQueue.length} data)...';
    notifyListeners();

    try {
      final payload = {
        'visits': visitsQueue,
        'orders': ordersQueue,
      };

      final result = await _apiService.syncOfflineData(payload);

      final syncedVisits = result['synced_visits'] as List<dynamic>? ?? [];
      final syncedOrders = result['synced_orders'] as List<dynamic>? ?? [];

      for (final item in syncedVisits) {
        final uuid = item['client_uuid']?.toString();
        if (uuid != null && uuid.isNotEmpty) {
          await _storage.removeVisitFromQueue(uuid);
        }
      }

      for (final item in syncedOrders) {
        final uuid = item['client_uuid']?.toString();
        if (uuid != null && uuid.isNotEmpty) {
          await _storage.removeOrderFromQueue(uuid);
        }
      }

      _isOnline = true;
      _syncMessage = 'Sinkronisasi offline berhasil diselesaikan!';
    } catch (e) {
      _syncMessage = 'Gagal sinkronisasi: ${e.toString().replaceAll('Exception: ', '')}';
    } finally {
      _isSyncing = false;
      await _refreshPendingCount();
    }
  }
}
