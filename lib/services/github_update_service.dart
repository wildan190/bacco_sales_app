import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class GithubUpdateInfo {
  final String tagName;
  final String name;
  final String body;
  final String htmlUrl;
  final String? apkDownloadUrl;

  GithubUpdateInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.htmlUrl,
    this.apkDownloadUrl,
  });
}

class GithubUpdateService {
  // Repository GitHub resmi untuk project ini
  static const String owner = 'wildan190';
  static const String repo = 'bacco_sales_app';

  static Future<GithubUpdateInfo?> checkForUpdate() async {
    try {
      final url = Uri.parse(
        'https://api.github.com/repos/$owner/$repo/releases/latest',
      );
      final response = await http.get(
        url,
        headers: {'Accept': 'application/vnd.github.v3+json'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final tagName = data['tag_name']?.toString() ?? '';
        final name = data['name']?.toString() ?? tagName;
        final body = data['body']?.toString() ?? 'Pembaruan baru tersedia.';
        final htmlUrl = data['html_url']?.toString() ?? '';

        // Cari file .apk di assets release dari GitHub Actions (utamakan arm64-v8a untuk HP modern)
        String? apkUrl;
        final assets = data['assets'] as List<dynamic>? ?? [];
        for (final asset in assets) {
          final assetName = asset['name']?.toString().toLowerCase() ?? '';
          if (assetName.contains('arm64-v8a') && assetName.endsWith('.apk')) {
            apkUrl = asset['browser_download_url']?.toString();
            break;
          }
        }
        if (apkUrl == null) {
          for (final asset in assets) {
            final assetName = asset['name']?.toString().toLowerCase() ?? '';
            if (assetName.endsWith('.apk')) {
              apkUrl = asset['browser_download_url']?.toString();
              break;
            }
          }
        }
        apkUrl ??= htmlUrl;

        return GithubUpdateInfo(
          tagName: tagName,
          name: name,
          body: body,
          htmlUrl: htmlUrl,
          apkDownloadUrl: apkUrl,
        );
      }
    } catch (e) {
      debugPrint('Check GitHub update error: $e');
    }
    return null;
  }

  static Future<void> downloadAndInstall(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
