import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'offline_sync_service.dart';

class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  factory LocalStorageService() => _instance;
  LocalStorageService._internal();

  static const String _keyStores = 'offline_cached_stores';
  static const String _keyProducts = 'offline_cached_products';
  static const String _keyCarriedProducts = 'offline_cached_carried_products';
  static const String _keySchedules = 'offline_cached_schedules';
  static const String _keyVisitedStoreIds = 'offline_visited_store_ids';
  static const String _keyVisitsQueue = 'offline_visits_queue';
  static const String _keyOrdersQueue = 'offline_orders_queue';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _asyncPrefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // --- Master Data Caching ---

  Future<void> saveStores(List<dynamic> storesJson) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keyStores, jsonEncode(storesJson));
  }

  Future<List<dynamic>> getStores() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keyStores);
    if (str == null || str.isEmpty) return [];
    try {
      return jsonDecode(str) as List<dynamic>;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveProducts(List<dynamic> productsJson) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keyProducts, jsonEncode(productsJson));
  }

  Future<List<dynamic>> getProducts() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keyProducts);
    if (str == null || str.isEmpty) return [];
    try {
      return jsonDecode(str) as List<dynamic>;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCarriedProducts(Map<String, dynamic> data) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keyCarriedProducts, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> getCarriedProducts() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keyCarriedProducts);
    if (str == null || str.isEmpty) return null;
    try {
      return jsonDecode(str) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSchedules(List<dynamic> schedulesJson) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keySchedules, jsonEncode(schedulesJson));
  }

  Future<List<dynamic>> getSchedules() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keySchedules);
    if (str == null || str.isEmpty) return [];
    try {
      return jsonDecode(str) as List<dynamic>;
    } catch (_) {
      return [];
    }
  }

  // --- Local Visited Store Status Tracking ---

  Future<void> markStoreVisitedToday(int storeId) async {
    final prefs = await _asyncPrefs;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final key = '${_keyVisitedStoreIds}_$today';
    final currentList = prefs.getStringList(key) ?? [];
    if (!currentList.contains(storeId.toString())) {
      currentList.add(storeId.toString());
      await prefs.setStringList(key, currentList);
    }
  }

  Future<bool> isStoreVisitedToday(int storeId) async {
    final prefs = await _asyncPrefs;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final key = '${_keyVisitedStoreIds}_$today';
    final currentList = prefs.getStringList(key) ?? [];
    return currentList.contains(storeId.toString());
  }

  // --- Offline Visits Queue ---

  Future<void> enqueueVisit(Map<String, dynamic> visitData) async {
    final prefs = await _asyncPrefs;
    final queue = await getVisitsQueue();
    queue.add(visitData);
    await prefs.setString(_keyVisitsQueue, jsonEncode(queue));

    final storeId = visitData['store_id'];
    if (storeId != null) {
      await markStoreVisitedToday(int.parse(storeId.toString()));
    }
    OfflineSyncService().refreshAndAutoSync();
  }

  Future<List<Map<String, dynamic>>> getVisitsQueue() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keyVisitsQueue);
    if (str == null || str.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(str);
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveVisitsQueue(List<Map<String, dynamic>> queue) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keyVisitsQueue, jsonEncode(queue));
  }

  Future<void> removeVisitFromQueue(String clientUuid) async {
    final queue = await getVisitsQueue();
    queue.removeWhere((item) => item['client_uuid'] == clientUuid);
    await saveVisitsQueue(queue);
  }

  // --- Offline Orders Queue ---

  Future<void> enqueueOrder(Map<String, dynamic> orderData) async {
    final prefs = await _asyncPrefs;
    final queue = await getOrdersQueue();
    queue.add(orderData);
    await prefs.setString(_keyOrdersQueue, jsonEncode(queue));
    OfflineSyncService().refreshAndAutoSync();
  }

  Future<List<Map<String, dynamic>>> getOrdersQueue() async {
    final prefs = await _asyncPrefs;
    final str = prefs.getString(_keyOrdersQueue);
    if (str == null || str.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(str);
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOrdersQueue(List<Map<String, dynamic>> queue) async {
    final prefs = await _asyncPrefs;
    await prefs.setString(_keyOrdersQueue, jsonEncode(queue));
  }

  Future<void> removeOrderFromQueue(String clientUuid) async {
    final queue = await getOrdersQueue();
    queue.removeWhere((item) => item['client_uuid'] == clientUuid);
    await saveOrdersQueue(queue);
  }

  Future<int> getPendingQueueCount() async {
    final visits = await getVisitsQueue();
    final orders = await getOrdersQueue();
    return visits.length + orders.length;
  }

  Future<void> clearAllQueues() async {
    final prefs = await _asyncPrefs;
    await prefs.remove(_keyVisitsQueue);
    await prefs.remove(_keyOrdersQueue);
  }
}
