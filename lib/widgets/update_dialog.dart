import 'package:flutter/material.dart';
import '../services/github_update_service.dart';

class UpdateDialog extends StatelessWidget {
  final GithubUpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  static Future<void> checkAndShow(BuildContext context, {bool manualCheck = false}) async {
    try {
      final update = await GithubUpdateService.checkForUpdate();
      if (update != null && context.mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: true, // Opsional: user bisa menutup dialog tanpa memaksa
          builder: (ctx) => UpdateDialog(updateInfo: update),
        );
      } else if (manualCheck && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aplikasi Anda sudah menggunakan versi terbaru.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (manualCheck && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memeriksa pembaruan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
              Icons.system_update_rounded,
              color: Colors.brown.shade800,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pembaruan Tersedia',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  updateInfo.name,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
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
            const Text(
              'Versi baru aplikasi telah tersedia dari build GitHub Actions. Anda dapat memperbarui sekarang secara opsional (tidak wajib):',
              style: TextStyle(fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                updateInfo.body,
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Nanti', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.brown.shade800,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.download_rounded, size: 16),
          label: const Text('Update Sekarang'),
          onPressed: () {
            Navigator.pop(context);
            if (updateInfo.apkDownloadUrl != null) {
              GithubUpdateService.downloadAndInstall(
                updateInfo.apkDownloadUrl!,
              );
            }
          },
        ),
      ],
    );
  }
}
