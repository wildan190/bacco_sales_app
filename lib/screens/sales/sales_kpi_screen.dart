import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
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
    final kpiProvider = Provider.of<KpiProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final kpi = kpiProvider.salesKpi;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Target & KPI Saya'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => kpiProvider.loadSalesKpi(forceRefresh: true),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => authProvider.logout(),
          ),
        ],
      ),
      body: kpiProvider.isLoading && kpi == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => kpiProvider.loadSalesKpi(forceRefresh: true),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: kpi == null
                    ? Center(
                        child: Text(
                          kpiProvider.errorMessage ?? 'Belum ada target yang ditentukan.',
                          style: const TextStyle(color: Colors.black54),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: kpi.actualRevenue >= kpi.targetRevenue && kpi.targetRevenue > 0
                                  ? Colors.green.shade100
                                  : Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: kpi.actualRevenue >= kpi.targetRevenue && kpi.targetRevenue > 0
                                    ? Colors.green
                                    : Colors.amber.shade700,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  kpi.actualRevenue >= kpi.targetRevenue && kpi.targetRevenue > 0
                                      ? Icons.check_circle
                                      : Icons.timeline,
                                  color: kpi.actualRevenue >= kpi.targetRevenue && kpi.targetRevenue > 0
                                      ? Colors.green.shade800
                                      : Colors.amber.shade900,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        kpi.status,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Colors.brown.shade900,
                                        ),
                                      ),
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
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: Padding(
                              padding: const EdgeInsets.all(18.0),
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
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: (kpi.revenueAchievementPercentage / 100).clamp(0.0, 1.0),
                                      minHeight: 12,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        kpi.revenueAchievementPercentage >= 100 ? Colors.green : Colors.amber.shade800,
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
                          ),
                          const SizedBox(height: 16),

                          // Visit Target Card
                          Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: Padding(
                              padding: const EdgeInsets.all(18.0),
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
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: (kpi.visitAchievementPercentage / 100).clamp(0.0, 1.0),
                                      minHeight: 12,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        kpi.visitAchievementPercentage >= 100 ? Colors.green : Colors.blue,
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
                          ),
                          const SizedBox(height: 16),

                          // Total Transactions Metric Card
                          Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.brown.shade100,
                                child: Icon(Icons.receipt_long, color: Colors.brown.shade800),
                              ),
                              title: const Text('Total Transaksi POS'),
                              subtitle: const Text('Transaksi berhasil bulan ini'),
                              trailing: Text(
                                '${kpi.totalTransactions}',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
    );
  }
}
