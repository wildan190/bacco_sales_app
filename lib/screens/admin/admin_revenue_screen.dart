import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/kpi_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/text_editing_controller_scope.dart';
import 'admin_visit_gallery_screen.dart';

class AdminRevenueScreen extends StatefulWidget {
  const AdminRevenueScreen({super.key});

  @override
  State<AdminRevenueScreen> createState() => _AdminRevenueScreenState();
}

class _AdminRevenueScreenState extends State<AdminRevenueScreen> {
  final currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<KpiProvider>(context, listen: false).loadAdminDashboard();
    });
  }

  Future<void> _showSetTargetModal() async {
    final apiService = ApiService();
    final kpiProvider = Provider.of<KpiProvider>(context, listen: false);

    // Fetch active sales users for dropdown
    List<dynamic> salesList = [];
    try {
      salesList = await apiService.getSalesDropdown();
    } catch (_) {}

    if (salesList.isEmpty && mounted) {
      AntdToast.show('Belum ada sales user yang terdaftar.');
      return;
    }

    if (!mounted) return;

    int selectedUserId = salesList.first['id'];
    await AntdDialog(
      title: const Text('Tetapkan Target Sales (KPI)'),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const ['', '', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) {
            final token = AntdTheme.ofToken(context);
            final selectedSales = salesList.firstWhere(
              (s) => s['id'] == selectedUserId,
              orElse: () => salesList.first,
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih Sales',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdBox(
                  style: AntdBoxStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    radius: BorderRadius.circular(8),
                    border: Border.all(color: token.border.color),
                    color: token.colorBgContainer,
                  ),
                  onTap: () {
                    AntdActionSheet.show(
                      salesList
                          .map(
                            (s) => AntdSheetAction(
                              title: Text(
                                '${s['name']} (${s['phone'] ?? s['email']})',
                              ),
                              onTap: (_) => setModalState(
                                () => selectedUserId = s['id'] as int,
                              ),
                            ),
                          )
                          .toList(),
                      cancelText: const Text('Batal'),
                    );
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${selectedSales['name']} (${selectedSales['phone'] ?? selectedSales['email']})',
                        ),
                      ),
                      const AntdIcon(icon: AntdIcons.down),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Target Revenue (Rp)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[0].text,
                  keyboardType: TextInputType.number,
                  prefix: const Text('Rp '),
                  placeholder: const Text('15000000'),
                  onChange: (v) => controllers[0].text = v ?? '',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Target Jumlah Kunjungan',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[1].text,
                  keyboardType: TextInputType.number,
                  placeholder: const Text('40'),
                  onChange: (v) => controllers[1].text = v ?? '',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Catatan Target (opsional)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[2].text,
                  placeholder: const Text(''),
                  onChange: (v) => controllers[2].text = v ?? '',
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AntdButton(
                        fill: AntdButtonFill.none,
                        onTap: () => close(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AntdButton(
                        fill: AntdButtonFill.solid,
                        onTap: () async {
                          final targetRev =
                              double.tryParse(controllers[0].text.trim()) ??
                              0.0;
                          final targetVis =
                              int.tryParse(controllers[1].text.trim()) ?? 0;
                          final notes = controllers[2].text.trim();

                          if (targetRev <= 0) {
                            AntdToast.show(
                              'Target revenue harus lebih dari 0.',
                            );
                            return;
                          }

                          close();
                          final now = DateTime.now();
                          final success = await kpiProvider.saveTarget(
                            userId: selectedUserId,
                            month: now.month,
                            year: now.year,
                            targetRevenue: targetRev,
                            targetVisits: targetVis,
                            notes: notes,
                          );

                          if (mounted) {
                            AntdToast.show(
                              success
                                  ? 'Target KPI berhasil disimpan!'
                                  : 'Gagal menyimpan target.',
                              position: AntdToastPosition.bottom,
                              toast: AntdToast(
                                type: success
                                    ? AntdToastType.success
                                    : AntdToastType.fail,
                              ),
                            );
                          }
                        },
                        child: const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ).open<void>();
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final kpiProvider = Provider.of<KpiProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final summary = kpiProvider.adminSummary;

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          AntdNavBar(
            title: const Text('Laporan Revenue & KPI Admin'),
            safeArea: AntdPosition.top,
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
            ),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AntdIcon(
                  icon: AntdIcons.addSquare,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: _showSetTargetModal,
                ),
                const SizedBox(width: 4),
                AntdIcon(
                  icon: AntdIcons.loop,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () =>
                      kpiProvider.loadAdminDashboard(forceRefresh: true),
                ),
                const SizedBox(width: 4),
                AntdIcon(
                  child: const Icon(Icons.logout, color: Colors.white, size: 22),
                  onTap: () => authProvider.logout(),
                ),
              ],
            ),
          ),
          Expanded(
            child: kpiProvider.isLoading && summary == null
                ? const Center(child: AntdLoading())
                : RefreshIndicator(
                    onRefresh: () =>
                        kpiProvider.loadAdminDashboard(forceRefresh: true),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Total Overall Revenue Card
                          AntdBox(
                            style: AntdBoxStyle(
                              color: BaccoColors.primaryDark,
                              radius: BorderRadius.circular(16),
                              padding: const EdgeInsets.all(20.0),
                              shadows: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    AntdIcon(
                                      icon: AntdIcons.payCircle,
                                      style: AntdIconStyle(
                                        color: BaccoColors.accent,
                                        size: 24,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'TOTAL REVENUE KESELURUHAN',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  summary != null
                                      ? currencyFormatter.format(
                                          summary.totalRevenue,
                                        )
                                      : 'Rp 0',
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Total Transaksi: ${summary?.totalOrders ?? 0}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'Kunjungan: ${summary?.totalVisits ?? 0}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                AntdProgressBar(
                                  percent:
                                      (summary != null &&
                                              summary.totalTargetRevenue > 0
                                          ? (summary.totalRevenue /
                                                    summary.totalTargetRevenue)
                                                .clamp(0.0, 1.0)
                                          : 0.0) *
                                      100,
                                  stroke: 6,
                                  style: const AntdProgressBarStyle(
                                    color: Colors.white24,
                                    progressColor: BaccoColors.accent,
                                    radius: 4.0,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Target Keseluruhan: ${summary != null ? currencyFormatter.format(summary.totalTargetRevenue) : "Rp 0"} (${summary?.targetAchievementPercentage.toStringAsFixed(1) ?? "0"}%)',
                                  style: const TextStyle(
                                    color: BaccoColors.accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Quick Shortcut: Foto Kunjungan Sales
                          AntdBox(
                            style: AntdBoxStyle(
                              color: Colors.brown.shade50,
                              radius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.brown.shade200),
                              padding: const EdgeInsets.all(12),
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const AdminVisitGalleryScreen(),
                                ),
                              );
                            },
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: BaccoColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.photo_library_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Galeri Foto Kunjungan Sales',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Lihat foto check-in, detail toko, jam, dan lokasi GPS',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: token.colorPrimary,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Section Title & Set Target Action
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Kinerja Masing-Masing Sales',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              AntdButton(
                                fill: AntdButtonFill.none,
                                icon: const AntdIcon(
                                  icon: AntdIcons.add,
                                  style: AntdIconStyle(size: 16),
                                ),
                                onTap: _showSetTargetModal,
                                child: const Text('Set Target'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Sales Breakdown List
                          if (kpiProvider.salesBreakdown.isEmpty)
                            const AntdCard(
                              child: Padding(
                                padding: EdgeInsets.all(24.0),
                                child: Center(
                                  child: Text(
                                    'Belum ada data penjualan sales.',
                                  ),
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: kpiProvider.salesBreakdown.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final sales =
                                    kpiProvider.salesBreakdown[index];
                                final rank = index + 1;

                                return AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: BorderRadius.circular(14),
                                    padding: const EdgeInsets.all(16.0),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          AntdBox(
                                            style: AntdBoxStyle(
                                              size: 32,
                                              alignment: Alignment.center,
                                              radius: BorderRadius.circular(16),
                                              color: rank == 1
                                                  ? BaccoColors.accent
                                                  : token.colorFill.secondary,
                                              textStyle: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                                color: rank == 1
                                                    ? BaccoColors.primaryDark
                                                    : token.colorText,
                                              ),
                                            ),
                                            child: Text('#$rank'),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  sales.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                                Text(
                                                  '${sales.email} • ${sales.phone ?? "-"}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.black54,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.brown.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Column(
                                              children: [
                                                const Text(
                                                  'Skor KPI',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: Colors.black54,
                                                  ),
                                                ),
                                                Text(
                                                  '${sales.kpiScore}',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                    color: BaccoColors
                                                        .primaryDark,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const AntdDivider(),

                                      // Revenue Stats
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Revenue Tercapai',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                              Text(
                                                currencyFormatter.format(
                                                  sales.actualRevenue,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              const Text(
                                                'Target Revenue',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                              Text(
                                                currencyFormatter.format(
                                                  sales.targetRevenue,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),

                                      // Progress Bar Revenue
                                      AntdProgressBar(
                                        percent: (sales
                                                    .revenueAchievementPercentage)
                                                .clamp(0.0, 100.0),
                                        stroke: 8,
                                        style: AntdProgressBarStyle(
                                          color: Colors.grey.shade200,
                                          progressColor:
                                              sales.revenueAchievementPercentage >=
                                                  100
                                              ? Colors.green
                                              : Colors.brown,
                                          radius: 4.0,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Realisasi Revenue: ${sales.revenueAchievementPercentage.toStringAsFixed(1)}%',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.black54,
                                            ),
                                          ),
                                          Text(
                                            'Kunjungan: ${sales.actualVisits}/${sales.targetVisits} (${sales.visitAchievementPercentage.toStringAsFixed(0)}%)',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.black54,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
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
