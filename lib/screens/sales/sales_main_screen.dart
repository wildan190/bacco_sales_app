import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';
import 'package:provider/provider.dart';

import 'order_history_screen.dart';
import 'sales_inventory_screen.dart';
import 'sales_kpi_screen.dart';
import 'store_list_screen.dart';
import '../../config/antd_app_theme.dart';
import '../../services/offline_sync_service.dart';
import '../../widgets/keep_alive_page.dart';

class SalesMainScreen extends StatefulWidget {
  const SalesMainScreen({super.key});

  @override
  State<SalesMainScreen> createState() => _SalesMainScreenState();
}

class _SalesMainScreenState extends State<SalesMainScreen> {
  final ValueNotifier<int> _currentIndex = ValueNotifier(0);
  late final PageController _pageController;

  final List<Widget> _screens = const [
    SalesKpiScreen(),
    StoreListScreen(),
    SalesInventoryScreen(),
    OrderHistoryScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _currentIndex.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _currentIndex.value) return;
    _currentIndex.value = index;
    _pageController.jumpToPage(index);
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: SafeArea(
        top: true,
        child: Column(
          children: [
            Consumer<OfflineSyncService>(
              builder: (context, syncService, child) {
                if (syncService.isOnline && syncService.pendingCount == 0 && !syncService.isSyncing) {
                  if (!kDebugMode) {
                    return const SizedBox.shrink();
                  }
                  // In Debug Mode, show a subtle Debug indicator bar
                  return Container(
                    width: double.infinity,
                    color: Colors.purple.shade900,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bug_report_rounded, color: Colors.amber, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          'DEBUG MODE',
                          style: TextStyle(
                            color: Colors.amber.shade200,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: () {
                            if (syncService.isOnline) {
                              syncService.markOffline();
                            } else {
                              syncService.markOnline();
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              syncService.isOnline ? 'Simulasi Offline' : 'Simulasi Online',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                Color bgColor = Colors.orange.shade800;
                IconData icon = Icons.wifi_off_rounded;
                String text = 'Modus Offline - ${syncService.pendingCount} data tersimpan di HP';

                if (syncService.isSyncing) {
                  bgColor = Colors.blue.shade800;
                  icon = Icons.sync_rounded;
                  text = syncService.syncMessage ?? 'Menyingkronkan data offline...';
                } else if (!syncService.isOnline) {
                  bgColor = Colors.deepOrange.shade800;
                  icon = Icons.wifi_off_rounded;
                  text = 'Modus Offline (Area Tanpa Sinyal) - ${syncService.pendingCount} data tersimpan di HP';
                } else if (syncService.syncMessage != null && syncService.syncMessage!.isNotEmpty) {
                  bgColor = Colors.green.shade800;
                  icon = Icons.check_circle_rounded;
                  text = syncService.syncMessage!;
                } else if (syncService.pendingCount > 0) {
                  bgColor = Colors.amber.shade900;
                  icon = Icons.cloud_upload_rounded;
                  text = 'Tersambung Internet - Menyingkronkan ${syncService.pendingCount} data otomatis...';
                }

                return Container(
                  width: double.infinity,
                  color: bgColor,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(icon, color: Colors.white, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          children: [
                            if (kDebugMode)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.purple.shade900,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'DEBUG',
                                  style: TextStyle(
                                    color: Colors.amber,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Text(
                                text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [for (final screen in _screens) KeepAlivePage(child: screen)],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: _currentIndex,
        builder: (context, currentIndex, child) => AntdTabBar(
          activeIndex: currentIndex,
          onChange: _selectTab,
          safeArea: AntdPosition.bottom,
          style: const AntdTabBarStyle(
            bodyStyle: AntdBoxStyle(color: BaccoColors.surface),
          ),
          items: const [
            AntdTabBarItem(
              icon: Icon(Icons.insights_rounded),
              title: Text('Target KPI'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.storefront_rounded),
              title: Text('Rute Toko'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.inventory_2_rounded),
              title: Text('Stok Bawaan'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.history_rounded),
              title: Text('Riwayat'),
            ),
          ],
        ),
      ),
    );
  }
}
