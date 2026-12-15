import 'package:flutter/material.dart';

import 'admin_revenue_screen.dart';
import 'admin_schedule_screen.dart';
import 'admin_visit_gallery_screen.dart';
import 'product_management_screen.dart';
import 'store_management_screen.dart';
import 'user_management_screen.dart';
import '../../widgets/changelog_dialog.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ChangelogDialog.checkAndShow(context);
    });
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
    return Scaffold(
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final screen in _screens) KeepAlivePage(child: screen)],
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: _currentIndex,
        builder: (context, currentIndex, child) => BottomNavigationBar(
          currentIndex: currentIndex,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: Colors.brown.shade900,
          unselectedItemColor: Colors.grey.shade600,
          selectedFontSize: 10,
          unselectedFontSize: 9,
          onTap: _selectTab,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.analytics_rounded),
              label: 'Revenue',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_rounded),
              label: 'Produk',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.store_mall_directory_rounded),
              label: 'Toko',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month_rounded),
              label: 'Jadwal',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.photo_library_rounded),
              label: 'Foto',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_alt_rounded),
              label: 'User',
            ),
          ],
        ),
      ),
    );
  }
}
