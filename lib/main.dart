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
            seedColor: const Color(0xFF4E342E), // Brown 800
            primary: const Color(0xFF4E342E),
            secondary: const Color(0xFFFFB300), // Amber 700
            surface: const Color(0xFFFAF8F5),
          ),
          scaffoldBackgroundColor: const Color(0xFFF7F5F0),
          appBarTheme: const AppBarTheme(elevation: 0, centerTitle: false),
          cardTheme: CardThemeData(
            elevation: 1.5,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            color: Colors.white,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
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
            isChecking: provider.isLoading && provider.user == null,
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
