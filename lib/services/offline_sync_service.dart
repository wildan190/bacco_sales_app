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
  Timer? _autoHideTimer;

  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  int get pendingCount => _pendingCount;
  String? get syncMessage => _syncMessage;

  void init() {
    refreshAndAutoSync();
    _startConnectivityMonitoring();
  }

  void disposeService() {
    _connectivityTimer?.cancel();
    _autoHideTimer?.cancel();
  }

  void _startConnectivityMonitoring() {
    _connectivityTimer?.cancel();
    // Hanya cek berkala tiap 60 detik jika sedang offline atau ada antrian data pending
    _connectivityTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!_isOnline || _pendingCount > 0) {
        checkConnectivity();
      }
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
    }
    refreshAndAutoSync();
  }

  void markOnline() {
    if (!_isOnline) {
      _isOnline = true;
    }
    refreshAndAutoSync();
  }

  Future<void> refreshAndAutoSync() async {
    _pendingCount = await _storage.getPendingQueueCount();
    notifyListeners();

    if (_isOnline && _pendingCount > 0 && !_isSyncing) {
      syncPendingData();
    }
  }

  Future<void> syncPendingData() async {
    if (_isSyncing) return;

    final visitsQueue = await _storage.getVisitsQueue();
    final ordersQueue = await _storage.getOrdersQueue();

    if (visitsQueue.isEmpty && ordersQueue.isEmpty) {
      _pendingCount = 0;
      _isSyncing = false;
      notifyListeners();
      return;
    }

    _isSyncing = true;
    _autoHideTimer?.cancel();
    _syncMessage = 'Menyingkronkan ${visitsQueue.length + ordersQueue.length} data offline...';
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
      _syncMessage = 'Sinkronisasi otomatis selesai! ✅';
      _pendingCount = await _storage.getPendingQueueCount();
      notifyListeners();

      // Auto-hide success message after 3 seconds
      _autoHideTimer?.cancel();
      _autoHideTimer = Timer(const Duration(seconds: 3), () {
        if (_pendingCount == 0 && !_isSyncing) {
          _syncMessage = null;
          notifyListeners();
        }
      });
    } catch (e) {
      _syncMessage = 'Gagal sinkronisasi: ${e.toString().replaceAll('Exception: ', '')}';
    } finally {
      _isSyncing = false;
      _pendingCount = await _storage.getPendingQueueCount();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    disposeService();
    super.dispose();
  }
}
