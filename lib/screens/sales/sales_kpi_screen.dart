import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/kpi_provider.dart';

class SalesKpiScreen extends StatefulWidget {
  const SalesKpiScreen({super.key});

  @override
  State<SalesKpiScreen> createState() => _SalesKpiScreenState();
}

class _SalesKpiScreenState extends State<SalesKpiScreen> {
  final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<KpiProvider>(context, listen: false).loadSalesKpi();
    });
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final kpiProvider = Provider.of<KpiProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final kpi = kpiProvider.salesKpi;
    final isAchieved = kpi != null && kpi.actualRevenue >= kpi.targetRevenue && kpi.targetRevenue > 0;

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          AntdNavBar(
            safeArea: AntdPosition.top,
            title: const Text('Target & KPI Saya'),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AntdIcon(
                  child: const Icon(Icons.refresh, color: Colors.white),
                  onTap: () => kpiProvider.loadSalesKpi(forceRefresh: true),
                ),
                const SizedBox(width: 8),
                AntdIcon(
                  child: const Icon(Icons.logout, color: Colors.white),
                  onTap: () => authProvider.logout(),
                ),
              ],
            ),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              rightExpanded: false,
            ),
          ),
          Expanded(
            child: kpiProvider.isLoading && kpi == null
                ? const Center(child: AntdLoading(circular: true))
                : RefreshIndicator(
                    color: BaccoColors.primary,
                    onRefresh: () => kpiProvider.loadSalesKpi(forceRefresh: true),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16.0),
                      child: kpi == null
                          ? Padding(
                              padding: const EdgeInsets.only(top: 80),
                              child: AntdEmpty(
                                description: Text(
                                  kpiProvider.errorMessage ?? 'Belum ada target yang ditentukan.',
                                ),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Status Badge
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: isAchieved ? Colors.green.shade100 : Colors.amber.shade100,
                                    radius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isAchieved ? Colors.green : Colors.amber.shade700,
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isAchieved ? Icons.check_circle : Icons.timeline,
                                        color: isAchieved ? Colors.green.shade800 : Colors.amber.shade900,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            AntdTag(
                                              color: isAchieved ? AntdColor.success : AntdColor.warning,
                                              fill: AntdTagFill.solid,
                                              child: Text(
                                                kpi.status,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Periode: Bulan ${kpi.periodMonth}/${kpi.periodYear} • Sisa ${kpi.daysRemainingInMonth} hari',
                                              style: const TextStyle(fontSize: 12, color: Colors.black54),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Revenue Target Card
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: BorderRadius.circular(14),
                                    padding: const EdgeInsets.all(18.0),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.08),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Row(
                                            children: [
                                              Icon(Icons.monetization_on, color: Colors.green),
                                              SizedBox(width: 8),
                                              Text(
                                                'Target Revenue',
                                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${kpi.revenueAchievementPercentage.toStringAsFixed(1)}%',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: kpi.revenueAchievementPercentage >= 100
                                                  ? Colors.green
                                                  : Colors.brown.shade800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        height: 12,
                                        child: AntdProgressBar(
                                          percent: kpi.revenueAchievementPercentage.clamp(0.0, 100.0),
                                          stroke: 12,
                                          style: AntdProgressBarStyle(
                                            color: Colors.grey.shade200,
                                            progressColor: kpi.revenueAchievementPercentage >= 100
                                                ? Colors.green
                                                : Colors.amber.shade800,
                                            radius: 8,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('Tercapai', style: TextStyle(fontSize: 12, color: Colors.black54)),
                                              Text(
                                                currencyFormatter.format(kpi.actualRevenue),
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                              ),
                                            ],
                                          ),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              const Text('Target', style: TextStyle(fontSize: 12, color: Colors.black54)),
                                              Text(
                                                currencyFormatter.format(kpi.targetRevenue),
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      if (kpi.revenueRemaining > 0) ...[
                                        const Divider(height: 24),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('Kurang Target:', style: TextStyle(fontSize: 12, color: Colors.red)),
                                            Text(
                                              currencyFormatter.format(kpi.revenueRemaining),
                                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('Kebutuhan Harian (Run Rate):', style: TextStyle(fontSize: 12, color: Colors.black54)),
                                            Text(
                                              '${currencyFormatter.format(kpi.dailyRevenueRunRateNeeded)}/hari',
                                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Visit Target Card
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: BorderRadius.circular(14),
                                    padding: const EdgeInsets.all(18.0),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.08),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Row(
                                            children: [
                                              Icon(Icons.store, color: Colors.blue),
                                              SizedBox(width: 8),
                                              Text(
                                                'Target Kunjungan Toko',
                                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${kpi.visitAchievementPercentage.toStringAsFixed(1)}%',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: kpi.visitAchievementPercentage >= 100 ? Colors.green : Colors.blue,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        height: 12,
                                        child: AntdProgressBar(
                                          percent: kpi.visitAchievementPercentage.clamp(0.0, 100.0),
                                          stroke: 12,
                                          style: AntdProgressBarStyle(
                                            color: Colors.grey.shade200,
                                            progressColor: kpi.visitAchievementPercentage >= 100 ? Colors.green : Colors.blue,
                                            radius: 8,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Realisasi: ${kpi.actualVisits} Toko', style: const TextStyle(fontWeight: FontWeight.bold)),
                                          Text('Target: ${kpi.targetVisits} Toko', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Total Transactions Metric Card
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.grey.shade200),
                                    padding: const EdgeInsets.all(14.0),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      AntdBox(
                                        style: AntdBoxStyle(
                                          color: Colors.brown.shade100,
                                          radius: BorderRadius.circular(24),
                                          width: 44,
                                          height: 44,
                                          alignment: Alignment.center,
                                        ),
                                        child: Icon(Icons.receipt_long, color: Colors.brown.shade800),
                                      ),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Total Transaksi POS',
                                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'Transaksi berhasil bulan ini',
                                              style: TextStyle(color: Colors.black54, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${kpi.totalTransactions}',
                                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
