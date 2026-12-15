import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:provider/provider.dart';

import 'config/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/kpi_provider.dart';
import 'providers/pos_provider.dart';
import 'providers/product_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/store_provider.dart';
import 'services/offline_sync_service.dart';
import 'widgets/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  PaintingBinding.instance.imageCache.maximumSize = 60;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 25 * 1024 * 1024;

  // Initialize Google Maps renderer for Android.
  final GoogleMapsFlutterPlatform mapsImplementation =
      GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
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
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}
