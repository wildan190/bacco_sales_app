import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb, kReleaseMode;

class ApiConstants {
  static const String productionBaseUrl = 'https://api-bacco.phoenixtech.web.id/api';

  // Default URL depends on environment:
  // In release mode: https://api-bacco.phoenixtech.web.id/api
  // In debug mode: Android emulator uses 10.0.2.2, iOS/macOS uses 127.0.0.1
  static String get defaultBaseUrl {
    if (kReleaseMode || !kDebugMode) {
      return productionBaseUrl;
    }
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api';
    }
    try {
      if (Platform.isAndroid) {
        return 'http://10.0.2.2:8000/api';
      }
    } catch (_) {}
    return 'http://127.0.0.1:8000/api';
  }

  // Auth
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';

  // Stores
  static const String stores = '/stores';
  static String storeVisitStatus(int storeId) => '/stores/$storeId/visit-status';

  // Products
  static const String products = '/products';
  static const String lookupBarcode = '/products/lookup-barcode';
  static String product(int productId) => '/products/$productId';
  static String scanBarcode(int productId) => '/products/$productId/scan-barcode';
  static String generateStock(int productId) => '/products/$productId/generate-stock';

  // Visits
  static const String visits = '/visits';

  // Visit Schedules & Routes
  static const String schedules = '/schedules';
  static const String adminBulkSchedules = '/admin/schedules/bulk';

  // Orders / POS
  static const String orders = '/orders';
  static String orderReceipt(int orderId) => '/orders/$orderId/receipt';

  // Dashboard & KPI
  static const String salesMyTarget = '/sales/my-target';
  static const String adminRevenue = '/admin/reports/revenue';
  static const String adminTargets = '/admin/targets';

  // Admin Users
  static const String adminUsers = '/admin/users';
  static const String adminSalesUsers = '/admin/sales-users';

  // Sales Inventory (Stok Bawaan Kanvas)
  static const String salesInventory = '/sales/inventory';
  static const String salesInventoryProducts = '/sales/inventory/products';
  static const String salesInventoryHistory = '/sales/inventory/history';
  static const String adminInventory = '/admin/inventory';
}
