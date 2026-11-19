import 'package:flutter/foundation.dart';
import '../models/kpi.dart';
import '../services/api_service.dart';

class KpiProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  SalesKpi? _salesKpi;
  AdminRevenueSummary? _adminSummary;
  List<SalesPerformanceItem> _salesBreakdown = [];
  bool _isLoading = false;
  String? _errorMessage;

  SalesKpi? get salesKpi => _salesKpi;
  AdminRevenueSummary? get adminSummary => _adminSummary;
  List<SalesPerformanceItem> get salesBreakdown => _salesBreakdown;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadSalesKpi({bool forceRefresh = false}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await _apiService.getSalesKpi(forceRefresh: forceRefresh);
      _salesKpi = SalesKpi.fromJson(data);
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAdminDashboard({
    int? month,
    int? year,
    bool forceRefresh = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _apiService.getAdminRevenueReport(
        month: month,
        year: year,
        forceRefresh: forceRefresh,
      );
      _adminSummary = AdminRevenueSummary.fromJson(res['summary']);
      final breakdownList = res['sales_breakdown'] as List? ?? [];
      _salesBreakdown = breakdownList
          .map((item) => SalesPerformanceItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveTarget({
    required int userId,
    required int month,
    required int year,
    required double targetRevenue,
    required int targetVisits,
    String? notes,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiService.saveTarget({
        'user_id': userId,
        'period_month': month,
        'period_year': year,
        'target_revenue': targetRevenue,
        'target_visits': targetVisits,
        'notes': notes,
      });
      await loadAdminDashboard(month: month, year: year);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
