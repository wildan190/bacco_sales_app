import 'dart:io';

import 'api/api_client.dart';
import 'api/auth_api.dart';
import 'api/inventory_api.dart';
import 'api/kpi_api.dart';
import 'api/order_api.dart';
import 'api/product_api.dart';
import 'api/schedule_api.dart';
import 'api/store_api.dart';
import 'api/user_api.dart';
import 'api/visit_api.dart';

/// Facade pattern for API Services.
/// Delegates domain requests to modular API clients (`AuthApi`, `StoreApi`, `ProductApi`, etc.)
/// ensuring Clean Architecture and Single Responsibility Principle (SRP).
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final ApiClient _client = ApiClient();
  final AuthApi _authApi = AuthApi();
  final StoreApi _storeApi = StoreApi();
  final ProductApi _productApi = ProductApi();
  final VisitApi _visitApi = VisitApi();
  final OrderApi _orderApi = OrderApi();
  final KpiApi _kpiApi = KpiApi();
  final UserApi _userApi = UserApi();
  final ScheduleApi _scheduleApi = ScheduleApi();
  final InventoryApi _inventoryApi = InventoryApi();

  String get baseUrl => _client.baseUrl;
  String? get token => _client.token;

  Future<void> init() => _client.init();
  Future<void> setBaseUrl(String url) => _client.setBaseUrl(url);
  Future<void> setToken(String? token) => _client.setToken(token);

  // --- Auth Domain ---
  Future<Map<String, dynamic>> login(String email, String password) =>
      _authApi.login(email, password);

  Future<void> logout() => _authApi.logout();

  Future<Map<String, dynamic>> getMe({bool forceRefresh = false}) =>
      _authApi.getMe(forceRefresh: forceRefresh);

  Future<bool> pingServer() => _authApi.pingServer();

  Future<Map<String, dynamic>> syncOfflineData(Map<String, dynamic> payload) =>
      _authApi.syncOfflineData(payload);

  // --- Stores Domain ---
  Future<List<dynamic>> getStores({
    String? search,
    bool forceRefresh = false,
  }) =>
      _storeApi.getStores(search: search, forceRefresh: forceRefresh);

  Future<Map<String, dynamic>> getStoresPaginated({
    int page = 1,
    int perPage = 20,
    String? search,
    bool forceRefresh = false,
  }) =>
      _storeApi.getStoresPaginated(
        page: page,
        perPage: perPage,
        search: search,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> createStore(
    Map<String, dynamic> storeData, {
    File? photoFile,
  }) =>
      _storeApi.createStore(storeData, photoFile: photoFile);

  Future<Map<String, dynamic>> updateStore(
    int storeId,
    Map<String, dynamic> storeData, {
    File? photoFile,
  }) =>
      _storeApi.updateStore(storeId, storeData, photoFile: photoFile);

  Future<void> deleteStore(int storeId) => _storeApi.deleteStore(storeId);

  // --- Products Domain ---
  Future<List<dynamic>> getProducts({
    String? search,
    bool inStock = false,
    bool forceRefresh = false,
  }) =>
      _productApi.getProducts(
        search: search,
        inStock: inStock,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> createProduct(
    Map<String, dynamic> productData,
  ) =>
      _productApi.createProduct(productData);

  Future<Map<String, dynamic>> updateProduct(
    int productId,
    Map<String, dynamic> productData,
  ) =>
      _productApi.updateProduct(productId, productData);

  Future<Map<String, dynamic>> scanProductBarcode(
    int productId,
    String barcode,
  ) =>
      _productApi.scanProductBarcode(productId, barcode);

  Future<Map<String, dynamic>> generateProductStock(
    int productId,
    int quantity, {
    String? prefix,
  }) =>
      _productApi.generateProductStock(productId, quantity, prefix: prefix);

  // --- Store Visits Domain ---
  Future<List<dynamic>> getVisits({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage,
    int? page,
    bool forceRefresh = false,
  }) =>
      _visitApi.getVisits(
        storeId: storeId,
        userId: userId,
        date: date,
        search: search,
        hasPhoto: hasPhoto,
        perPage: perPage,
        page: page,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> getVisitsPaginated({
    int? storeId,
    int? userId,
    String? date,
    String? search,
    bool? hasPhoto,
    int? perPage,
    int? page,
    bool forceRefresh = false,
  }) =>
      _visitApi.getVisitsPaginated(
        storeId: storeId,
        userId: userId,
        date: date,
        search: search,
        hasPhoto: hasPhoto,
        perPage: perPage,
        page: page,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> recordVisit({
    required int storeId,
    File? photoFile,
    String? photoBase64,
    String? notes,
    double? latitude,
    double? longitude,
  }) =>
      _visitApi.recordVisit(
        storeId: storeId,
        photoFile: photoFile,
        photoBase64: photoBase64,
        notes: notes,
        latitude: latitude,
        longitude: longitude,
      );

  // --- Orders & POS Domain ---
  Future<List<dynamic>> getOrders({
    int? page,
    int? perPage,
    String? search,
    String? date,
    bool forceRefresh = false,
  }) =>
      _orderApi.getOrders(
        page: page,
        perPage: perPage,
        search: search,
        date: date,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> getOrdersPaginated({
    int? page,
    int? perPage,
    String? search,
    String? date,
    bool forceRefresh = false,
  }) =>
      _orderApi.getOrdersPaginated(
        page: page,
        perPage: perPage,
        search: search,
        date: date,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> createOrder(
    Map<String, dynamic> orderPayload,
  ) =>
      _orderApi.createOrder(orderPayload);

  Future<Map<String, dynamic>> getReceipt(
    int orderId, {
    bool forceRefresh = false,
  }) =>
      _orderApi.getReceipt(orderId, forceRefresh: forceRefresh);

  // --- KPI & Reports Domain ---
  Future<Map<String, dynamic>> getSalesKpi({bool forceRefresh = false}) =>
      _kpiApi.getSalesKpi(forceRefresh: forceRefresh);

  Future<Map<String, dynamic>> getAdminRevenueReport({
    int? month,
    int? year,
    bool forceRefresh = false,
  }) =>
      _kpiApi.getAdminRevenueReport(
        month: month,
        year: year,
        forceRefresh: forceRefresh,
      );

  Future<void> saveTarget(Map<String, dynamic> targetData) =>
      _kpiApi.saveTarget(targetData);

  // --- Admin User Management Domain ---
  Future<List<dynamic>> getAdminUsers({bool forceRefresh = false}) =>
      _userApi.getAdminUsers(forceRefresh: forceRefresh);

  Future<List<dynamic>> getSalesDropdown({bool forceRefresh = false}) =>
      _userApi.getSalesDropdown(forceRefresh: forceRefresh);

  Future<Map<String, dynamic>> createSalesUser(
    Map<String, dynamic> userData,
  ) =>
      _userApi.createSalesUser(userData);

  Future<Map<String, dynamic>> updateAdminUser(
    int userId,
    Map<String, dynamic> userData,
  ) =>
      _userApi.updateAdminUser(userId, userData);

  Future<void> changeSalesPassword(int userId, String newPassword) =>
      _userApi.changeSalesPassword(userId, newPassword);

  // --- Visit Schedules & Route Planning Domain ---
  Future<List<dynamic>> getSchedules({
    String? date,
    String? status,
    int? userId,
    bool forceRefresh = false,
  }) =>
      _scheduleApi.getSchedules(
        date: date,
        status: status,
        userId: userId,
        forceRefresh: forceRefresh,
      );

  Future<Map<String, dynamic>> createSchedule(
    Map<String, dynamic> scheduleData,
  ) =>
      _scheduleApi.createSchedule(scheduleData);

  Future<List<dynamic>> bulkAssignSchedules(
    Map<String, dynamic> payload,
  ) =>
      _scheduleApi.bulkAssignSchedules(payload);

  Future<Map<String, dynamic>> updateSchedule(
    int scheduleId,
    Map<String, dynamic> payload,
  ) =>
      _scheduleApi.updateSchedule(scheduleId, payload);

  Future<void> deleteSchedule(int scheduleId) =>
      _scheduleApi.deleteSchedule(scheduleId);

  // --- Sales Inventory (Stok Bawaan Kanvas) Domain ---
  Future<Map<String, dynamic>> getSalesInventory({String? date}) =>
      _inventoryApi.getSalesInventory(date: date);

  Future<Map<String, dynamic>> saveSalesInventory(
    Map<String, dynamic> payload,
  ) =>
      _inventoryApi.saveSalesInventory(payload);

  Future<Map<String, dynamic>> getSalesInventoryProducts() =>
      _inventoryApi.getSalesInventoryProducts();

  Future<List<dynamic>> getSalesInventoryHistory({
    int? page,
    int? perPage,
    String? startDate,
    String? endDate,
  }) =>
      _inventoryApi.getSalesInventoryHistory(
        page: page,
        perPage: perPage,
        startDate: startDate,
        endDate: endDate,
      );

  Future<Map<String, dynamic>> getSalesInventoryHistoryPaginated({
    int? page,
    int? perPage,
    String? startDate,
    String? endDate,
  }) =>
      _inventoryApi.getSalesInventoryHistoryPaginated(
        page: page,
        perPage: perPage,
        startDate: startDate,
        endDate: endDate,
      );

  Future<List<dynamic>> getAdminInventory({
    int? page,
    int? perPage,
    int? userId,
    String? date,
    String? startDate,
    String? endDate,
  }) =>
      _inventoryApi.getAdminInventory(
        page: page,
        perPage: perPage,
        userId: userId,
        date: date,
        startDate: startDate,
        endDate: endDate,
      );

  Future<Map<String, dynamic>> getAdminInventoryPaginated({
    int? page,
    int? perPage,
    int? userId,
    String? date,
    String? startDate,
    String? endDate,
  }) =>
      _inventoryApi.getAdminInventoryPaginated(
        page: page,
        perPage: perPage,
        userId: userId,
        date: date,
        startDate: startDate,
        endDate: endDate,
      );
}
