import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChangelogDialog extends StatelessWidget {
  const ChangelogDialog({super.key});

  static const String _changelogVersionKey = 'last_seen_changelog_v1_0_0';

  static Future<void> checkAndShow(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeen = prefs.getBool(_changelogVersionKey) ?? false;
    if (!hasSeen && context.mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const ChangelogDialog(),
      );
      await prefs.setBool(_changelogVersionKey, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.brown.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.rocket_launch_rounded,
              color: Colors.brown.shade800,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pembaruan Fitur Terbaru',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Catatan Perubahan Versi 1.0.0+1',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildItem(
              Icons.security_rounded,
              Colors.purple.shade800,
              'Dashboard SuperAdmin',
              'Manajemen penuh role SuperAdmin, pencarian cepat, statistik user, dan kontrol akses.',
            ),
            const SizedBox(height: 10),
            _buildItem(
              Icons.calendar_month_rounded,
              Colors.brown.shade800,
              'Rute Toko per Tanggal',
              'Sales dapat memilih tanggal kunjungan untuk melihat jadwal toko di tanggal tersebut.',
            ),
            const SizedBox(height: 10),
            _buildItem(
              Icons.print_rounded,
              Colors.indigo.shade800,
              'Cetak Struk Thermal RPP02N',
              'Pengiriman data bertahap (chunking) dan sanitasi karakter untuk cetak tanpa error.',
            ),
            const SizedBox(height: 10),
            _buildItem(
              Icons.bolt_rounded,
              Colors.amber.shade900,
              'Hemat Baterai & Bebas Panas',
              'Auto-stop GPS saat background, polling koneksi 20s, dan cache presisi bebas overheat.',
            ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.brown.shade800,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Mengerti & Lanjutkan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItem(IconData icon, Color color, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
