class SalesKpi {
  final int userId;
  final String salesName;
  final int periodMonth;
  final int periodYear;
  final double targetRevenue;
  final double actualRevenue;
  final double revenueRemaining;
  final double revenueAchievementPercentage;
  final int targetVisits;
  final int actualVisits;
  final int visitsRemaining;
  final double visitAchievementPercentage;
  final int totalTransactions;
  final int daysRemainingInMonth;
  final double dailyRevenueRunRateNeeded;
  final String status;

  SalesKpi({
    required this.userId,
    required this.salesName,
    required this.periodMonth,
    required this.periodYear,
    required this.targetRevenue,
    required this.actualRevenue,
    required this.revenueRemaining,
    required this.revenueAchievementPercentage,
    required this.targetVisits,
    required this.actualVisits,
    required this.visitsRemaining,
    required this.visitAchievementPercentage,
    required this.totalTransactions,
    required this.daysRemainingInMonth,
    required this.dailyRevenueRunRateNeeded,
    required this.status,
  });

  factory SalesKpi.fromJson(Map<String, dynamic> json) {
    return SalesKpi(
      userId: json['user_id'] is int ? json['user_id'] : int.parse(json['user_id'].toString()),
      salesName: json['sales_name'] ?? '',
      periodMonth: json['period_month'] is int ? json['period_month'] : int.parse(json['period_month'].toString()),
      periodYear: json['period_year'] is int ? json['period_year'] : int.parse(json['period_year'].toString()),
      targetRevenue: json['target_revenue'] != null ? double.parse(json['target_revenue'].toString()) : 0.0,
      actualRevenue: json['actual_revenue'] != null ? double.parse(json['actual_revenue'].toString()) : 0.0,
      revenueRemaining: json['revenue_remaining'] != null ? double.parse(json['revenue_remaining'].toString()) : 0.0,
      revenueAchievementPercentage: json['revenue_achievement_percentage'] != null
          ? double.parse(json['revenue_achievement_percentage'].toString())
          : 0.0,
      targetVisits: json['target_visits'] is int ? json['target_visits'] : int.tryParse(json['target_visits'].toString()) ?? 0,
      actualVisits: json['actual_visits'] is int ? json['actual_visits'] : int.tryParse(json['actual_visits'].toString()) ?? 0,
      visitsRemaining: json['visits_remaining'] is int ? json['visits_remaining'] : int.tryParse(json['visits_remaining'].toString()) ?? 0,
      visitAchievementPercentage: json['visit_achievement_percentage'] != null
          ? double.parse(json['visit_achievement_percentage'].toString())
          : 0.0,
      totalTransactions: json['total_transactions'] is int ? json['total_transactions'] : int.tryParse(json['total_transactions'].toString()) ?? 0,
      daysRemainingInMonth: json['days_remaining_in_month'] is int ? json['days_remaining_in_month'] : int.tryParse(json['days_remaining_in_month'].toString()) ?? 0,
      dailyRevenueRunRateNeeded: json['daily_revenue_run_rate_needed'] != null
          ? double.parse(json['daily_revenue_run_rate_needed'].toString())
          : 0.0,
      status: json['status'] ?? 'Sedang Berjalan',
    );
  }
}

class AdminRevenueSummary {
  final int periodMonth;
  final int periodYear;
  final double totalRevenue;
  final int totalOrders;
  final double averageOrderValue;
  final double totalTargetRevenue;
  final double targetAchievementPercentage;
  final int totalVisits;

  AdminRevenueSummary({
    required this.periodMonth,
    required this.periodYear,
    required this.totalRevenue,
    required this.totalOrders,
    required this.averageOrderValue,
    required this.totalTargetRevenue,
    required this.targetAchievementPercentage,
    required this.totalVisits,
  });

  factory AdminRevenueSummary.fromJson(Map<String, dynamic> json) {
    return AdminRevenueSummary(
      periodMonth: json['period_month'] is int ? json['period_month'] : int.parse(json['period_month'].toString()),
      periodYear: json['period_year'] is int ? json['period_year'] : int.parse(json['period_year'].toString()),
      totalRevenue: json['total_revenue'] != null ? double.parse(json['total_revenue'].toString()) : 0.0,
      totalOrders: json['total_orders'] is int ? json['total_orders'] : int.tryParse(json['total_orders'].toString()) ?? 0,
      averageOrderValue: json['average_order_value'] != null ? double.parse(json['average_order_value'].toString()) : 0.0,
      totalTargetRevenue: json['total_target_revenue'] != null ? double.parse(json['total_target_revenue'].toString()) : 0.0,
      targetAchievementPercentage: json['target_achievement_percentage'] != null
          ? double.parse(json['target_achievement_percentage'].toString())
          : 0.0,
      totalVisits: json['total_visits'] is int ? json['total_visits'] : int.tryParse(json['total_visits'].toString()) ?? 0,
    );
  }
}

class SalesPerformanceItem {
  final int userId;
  final String name;
  final String email;
  final String? phone;
  final double actualRevenue;
  final int totalOrders;
  final double targetRevenue;
  final double revenueAchievementPercentage;
  final int actualVisits;
  final int targetVisits;
  final double visitAchievementPercentage;
  final double kpiScore;

  SalesPerformanceItem({
    required this.userId,
    required this.name,
    required this.email,
    this.phone,
    required this.actualRevenue,
    required this.totalOrders,
    required this.targetRevenue,
    required this.revenueAchievementPercentage,
    required this.actualVisits,
    required this.targetVisits,
    required this.visitAchievementPercentage,
    required this.kpiScore,
  });

  factory SalesPerformanceItem.fromJson(Map<String, dynamic> json) {
    return SalesPerformanceItem(
      userId: json['user_id'] is int ? json['user_id'] : int.parse(json['user_id'].toString()),
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'],
      actualRevenue: json['actual_revenue'] != null ? double.parse(json['actual_revenue'].toString()) : 0.0,
      totalOrders: json['total_orders'] is int ? json['total_orders'] : int.tryParse(json['total_orders'].toString()) ?? 0,
      targetRevenue: json['target_revenue'] != null ? double.parse(json['target_revenue'].toString()) : 0.0,
      revenueAchievementPercentage: json['revenue_achievement_percentage'] != null
          ? double.parse(json['revenue_achievement_percentage'].toString())
          : 0.0,
      actualVisits: json['actual_visits'] is int ? json['actual_visits'] : int.tryParse(json['actual_visits'].toString()) ?? 0,
      targetVisits: json['target_visits'] is int ? json['target_visits'] : int.tryParse(json['target_visits'].toString()) ?? 0,
      visitAchievementPercentage: json['visit_achievement_percentage'] != null
          ? double.parse(json['visit_achievement_percentage'].toString())
          : 0.0,
      kpiScore: json['kpi_score'] != null ? double.parse(json['kpi_score'].toString()) : 0.0,
    );
  }
}
