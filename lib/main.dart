import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/kpi_provider.dart';
import 'providers/pos_provider.dart';
import 'providers/product_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/store_provider.dart';
import 'services/offline_sync_service.dart';
import 'screens/admin/admin_main_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/sales/sales_main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optimasi Image Cache & Memory Management untuk perangkat low/mid/flagship RAM
  // Mencegah GC thrashing & OOM pada chipset hemat daya (Unisoc, Helio, Exynos, dsb.)
  PaintingBinding.instance.imageCache.maximumSize = 100;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 * 1024 * 1024; // 40MB limit

  // Initialize Google Maps renderer for Android.
  final GoogleMapsFlutterPlatform mapsImplementation =
      GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
    // Fix: Force Hybrid Composition (AndroidViewSurface) instead of SurfaceProducer
    // to resolve "allocator 3.x is not supported" on Android devices and emulators
    mapsImplementation.useAndroidViewSurface = true;

    try {
      await mapsImplementation
          .initializeWithRenderer(AndroidMapRenderer.latest)
          .timeout(const Duration(milliseconds: 1500));
    } catch (_) {
      try {
        await mapsImplementation
            .initializeWithRenderer(AndroidMapRenderer.legacy)
            .timeout(const Duration(milliseconds: 1000));
      } catch (_) {}
    }
  }

  runApp(const BaccoApp());
}

class BaccoApp extends StatelessWidget {
  const BaccoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider()..checkAuthStatus(),
        ),
        ChangeNotifierProvider(create: (_) => OfflineSyncService()..init()),
        ChangeNotifierProvider(create: (_) => StoreProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => PosProvider()),
        ChangeNotifierProvider(create: (_) => KpiProvider()),
        ChangeNotifierProvider(create: (_) => ScheduleProvider()),
      ],
      child: MaterialApp(
        title: 'Bacco Kanvas',
        debugShowCheckedModeBanner: kDebugMode,
        locale: const Locale('id', 'ID'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF5D4037),
            primary: const Color(0xFF4E342E),
            secondary: const Color(0xFFC77700),
            surface: const Color(0xFFFCFAF8),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFF7F4F0),
            surfaceContainer: const Color(0xFFF2ECE6),
            surfaceContainerHigh: const Color(0xFFEBE5DF),
          ),
          scaffoldBackgroundColor: const Color(0xFFF8F5F2),
          appBarTheme: const AppBarTheme(
            elevation: 0,
            scrolledUnderElevation: 1,
            centerTitle: false,
            backgroundColor: Color(0xFF4E342E),
            foregroundColor: Colors.white,
          ),
          cardTheme: CardThemeData(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.black.withValues(alpha: 0.06), width: 1),
            ),
            margin: EdgeInsets.zero,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.12)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.12)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF4E342E), width: 1.5),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFF4E342E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF4E342E),
              side: const BorderSide(color: Color(0xFF4E342E)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            elevation: 3,
            indicatorColor: const Color(0xFF4E342E).withValues(alpha: 0.12),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4E342E),
                );
              }
              return const TextStyle(fontSize: 12, color: Colors.black54);
            }),
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authRoute = context
        .select<
          AuthProvider,
          ({bool isChecking, bool isAuthenticated, bool isAdmin})
        >(
          (provider) => (
            isChecking: provider.isCheckingAuth,
            isAuthenticated: provider.isAuthenticated,
            isAdmin: provider.isAdmin,
          ),
        );

    if (authRoute.isChecking) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF4E342E)),
              SizedBox(height: 16),
              Text(
                'Memuat Bacco Sales...',
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    if (!authRoute.isAuthenticated) {
      return const LoginScreen();
    }

    if (authRoute.isAdmin) {
      return const AdminMainScreen();
    }

    return const SalesMainScreen();
  }
}
