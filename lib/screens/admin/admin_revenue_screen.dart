import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/kpi.dart';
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

    List<dynamic> salesList = [];
    try {
      salesList = await apiService.getSalesDropdown();
    } catch (_) {}

    if (salesList.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada sales user yang terdaftar.')),
      );
      return;
    }

    if (!mounted) return;

    int selectedUserId = salesList.first['id'];
    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const ['', '', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Tetapkan Target Sales (KPI)'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: selectedUserId,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Sales',
                      ),
                      items: salesList.map<DropdownMenuItem<int>>((s) {
                        return DropdownMenuItem<int>(
                          value: s['id'] as int,
                          child: Text(
                            '${s['name']} (${s['phone'] ?? s['email']})',
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedUserId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controllers[0],
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Target Revenue (Rp)',
                        prefixText: 'Rp ',
                        hintText: '15000000',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controllers[1],
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Target Jumlah Kunjungan',
                        hintText: '40',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controllers[2],
                      decoration: const InputDecoration(
                        labelText: 'Catatan Target (opsional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final targetRev =
                        double.tryParse(controllers[0].text.trim()) ?? 0.0;
                    final targetVis =
                        int.tryParse(controllers[1].text.trim()) ?? 0;
                    final notes = controllers[2].text.trim();

                    if (targetRev <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Target revenue harus lebih dari 0.'),
                        ),
                      );
                      return;
                    }

                    Navigator.pop(ctx);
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            success
                                ? 'Target KPI berhasil disimpan!'
                                : 'Gagal menyimpan target.',
                          ),
                          backgroundColor: success ? Colors.green : Colors.red,
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade800,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kpiProvider = Provider.of<KpiProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final summary = kpiProvider.adminSummary;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F5F2),
      appBar: AppBar(
        title: const Text('Laporan Revenue & KPI Admin'),
        backgroundColor: Colors.brown.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_task),
            tooltip: 'Tetapkan Target',
            onPressed: _showSetTargetModal,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => authProvider.logout(),
          ),
        ],
      ),
      body: kpiProvider.isLoading && summary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () =>
                  kpiProvider.loadAdminDashboard(forceRefresh: true),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Total Overall Revenue Card (Light & Modern M3 Style)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.brown.shade200,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.brown.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.brown.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.monetization_on,
                                  color: Colors.brown.shade800,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'TOTAL REVENUE KESELURUHAN',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            summary != null
                                ? currencyFormatter.format(summary.totalRevenue)
                                : 'Rp 0',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.brown.shade900,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total Transaksi: ${summary?.totalOrders ?? 0}',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                'Kunjungan: ${summary?.totalVisits ?? 0}',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value:
                                  summary != null &&
                                      summary.totalTargetRevenue > 0
                                  ? (summary.totalRevenue /
                                            summary.totalTargetRevenue)
                                        .clamp(0.0, 1.0)
                                  : 0.0,
                              minHeight: 6,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.brown.shade700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Target Keseluruhan: ${summary != null ? currencyFormatter.format(summary.totalTargetRevenue) : "Rp 0"} (${summary?.targetAchievementPercentage.toStringAsFixed(1) ?? "0"}%)',
                            style: TextStyle(
                              color: Colors.brown.shade800,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick Shortcut: Galeri Foto Kunjungan Sales
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.brown.shade200),
                      ),
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.brown.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.photo_library_rounded,
                            color: Colors.brown.shade800,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'Galeri Foto Kunjungan Sales',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: const Text(
                          'Lihat foto check-in, detail toko, dan lokasi GPS',
                          style: TextStyle(fontSize: 11),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.brown.shade700,
                          size: 20,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdminVisitGalleryScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Leaderboard Top 3 Podium ──────────────────────────
                    if (kpiProvider.salesBreakdown.isNotEmpty) ...[
                      const Text(
                        '🏆 Peringkat Sales Terbaik (Leaderboard)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.brown.shade200),
                        ),
                        child: Column(
                          children: [
                            for (
                              var i = 0;
                              i < kpiProvider.salesBreakdown.take(3).length;
                              i++
                            ) ...[
                              if (i > 0) const SizedBox(height: 6),
                              _buildLeaderboardPodiumRow(
                                rank: i + 1,
                                sales: kpiProvider.salesBreakdown[i],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Section Title & Set Target Action
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Kinerja Masing-Masing Sales',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Set Target'),
                          onPressed: _showSetTargetModal,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Sales Breakdown List
                    if (kpiProvider.salesBreakdown.isEmpty)
                      const Card(
                        elevation: 0,
                        color: Colors.white,
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Center(
                            child: Text('Belum ada data penjualan sales.'),
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: kpiProvider.salesBreakdown.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final sales = kpiProvider.salesBreakdown[index];
                          final rank = index + 1;

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.shade200),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: rank == 1
                                          ? Colors.amber
                                          : Colors.grey.shade300,
                                      foregroundColor: rank == 1
                                          ? Colors.brown.shade900
                                          : Colors.black87,
                                      radius: 16,
                                      child: Text(
                                        '#$rank',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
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
                                        borderRadius: BorderRadius.circular(8),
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
                                              color: Colors.brown.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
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
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value:
                                        (sales.revenueAchievementPercentage /
                                                100)
                                            .clamp(0.0, 1.0),
                                    minHeight: 8,
                                    backgroundColor: Colors.grey.shade200,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      sales.revenueAchievementPercentage >= 100
                                          ? Colors.green
                                          : Colors.brown,
                                    ),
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
    );
  }

  Widget _buildLeaderboardPodiumRow({
    required int rank,
    required SalesPerformanceItem sales,
  }) {
    const medals = ['🥇', '🥈', '🥉'];
    final colors = [
      Colors.amber.shade700,
      Colors.blueGrey.shade600,
      Colors.brown.shade600,
    ];
    final color = colors[(rank - 1).clamp(0, colors.length - 1)];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Text(
            medals[(rank - 1).clamp(0, medals.length - 1)],
            style: const TextStyle(fontSize: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sales.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Pencapaian: ${sales.revenueAchievementPercentage.toStringAsFixed(1)}%',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          Text(
            currencyFormatter.format(sales.actualRevenue),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
