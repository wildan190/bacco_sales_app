import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';

import 'admin_revenue_screen.dart';
import 'admin_schedule_screen.dart';
import 'admin_visit_gallery_screen.dart';
import 'product_management_screen.dart';
import 'store_management_screen.dart';
import 'user_management_screen.dart';
import '../../config/antd_app_theme.dart';
import '../../widgets/keep_alive_page.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  final ValueNotifier<int> _currentIndex = ValueNotifier(0);
  late final PageController _pageController;

  final List<Widget> _screens = const [
    AdminRevenueScreen(),
    ProductManagementScreen(),
    StoreManagementScreen(),
    AdminScheduleScreen(),
    AdminVisitGalleryScreen(),
    UserManagementScreen(),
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
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final screen in _screens) KeepAlivePage(child: screen)],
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
              icon: Icon(Icons.analytics_rounded),
              title: Text('Revenue'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.inventory_2_rounded),
              title: Text('Produk'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.store_mall_directory_rounded),
              title: Text('Toko'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.calendar_month_rounded),
              title: Text('Jadwal'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.photo_library_rounded),
              title: Text('Foto'),
            ),
            AntdTabBarItem(
              icon: Icon(Icons.people_alt_rounded),
              title: Text('User'),
            ),
          ],
        ),
      ),
    );
  }
}
