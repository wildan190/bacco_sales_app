import 'dart:async';
import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/antd_app_theme.dart';
import '../../models/store.dart';
import '../../models/visit_schedule.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/store_provider.dart';
import 'visit_form_screen.dart';

class RouteNavigationScreen extends StatefulWidget {
  final VisitSchedule? initialSchedule;

  const RouteNavigationScreen({super.key, this.initialSchedule});

  @override
  State<RouteNavigationScreen> createState() => _RouteNavigationScreenState();
}

class _RouteNavigationScreenState extends State<RouteNavigationScreen> {
  final Completer<GoogleMapController> _mapCompleter = Completer();
  VisitSchedule? _activeSchedule;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};

  // Driving Mode State
  bool _isDrivingMode = false;
  StreamSubscription<Position>? _positionStreamSub;
  Position? _currentGpsPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final scheduleProvider = Provider.of<ScheduleProvider>(context, listen: false);
      await scheduleProvider.loadSchedules();

      if (widget.initialSchedule != null) {
        _activeSchedule = widget.initialSchedule;
      } else if (scheduleProvider.schedules.isNotEmpty) {
        _activeSchedule = scheduleProvider.selectedSchedule ?? scheduleProvider.schedules.first;
      }

      if (_activeSchedule != null) {
        _loadRouteForSchedule(_activeSchedule!);
      } else {
        _updateMarkersOnly();
      }
    });
  }

  @override
  void dispose() {
    _stopDrivingMode();
    super.dispose();
  }

  Future<void> _loadRouteForSchedule(VisitSchedule schedule) async {
    setState(() => _activeSchedule = schedule);

    final scheduleProvider = Provider.of<ScheduleProvider>(context, listen: false);
    final route = await scheduleProvider.computeRouteToStore(schedule);

    final Set<Polyline> newPolylines = {};
    if (route != null && route.polylinePoints.isNotEmpty) {
      newPolylines.add(
        Polyline(
          polylineId: const PolylineId('active_route'),
          points: route.polylinePoints,
          color: const Color(0xFF1E88E5), // Material Blue 600
          width: 6,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
      );
    }

    _polylines = newPolylines;
    _buildMarkers();

    // In normal mode, fit map bounds
    if (!_isDrivingMode && route != null && route.polylinePoints.isNotEmpty) {
      _fitMapToPoints(route.polylinePoints);
    }
  }

  void _updateMarkersOnly() {
    _buildMarkers();
    setState(() {});
  }

  void _buildMarkers() {
    final scheduleProvider = Provider.of<ScheduleProvider>(context, listen: false);
    final Set<Marker> newMarkers = {};

    // 1. Sales current GPS position marker
    final gpsPos = _currentGpsPosition ?? scheduleProvider.currentPosition;

    if (gpsPos != null) {
      newMarkers.add(
        Marker(
          markerId: const MarkerId('my_gps_location'),
          position: LatLng(gpsPos.latitude, gpsPos.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: const InfoWindow(title: 'Lokasi Anda (GPS Sales)'),
          rotation: gpsPos.heading,
        ),
      );
    }

    // 2. Store schedule markers
    for (final s in scheduleProvider.schedules) {
      if (s.storeLatitude != null && s.storeLongitude != null) {
        final isSelected = _activeSchedule?.id == s.id;
        final isDone = s.isCompleted;

        newMarkers.add(
          Marker(
            markerId: MarkerId('store_${s.id}'),
            position: LatLng(s.storeLatitude!, s.storeLongitude!),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              isDone
                  ? BitmapDescriptor.hueGreen
                  : (isSelected ? BitmapDescriptor.hueRed : BitmapDescriptor.hueOrange),
            ),
            infoWindow: InfoWindow(
              title: '#${s.sequence}. ${s.storeName}',
              snippet: isDone ? 'Selesai Dikunjungi ✅' : s.storeAddress,
            ),
            onTap: () => _loadRouteForSchedule(s),
          ),
        );
      }
    }

    setState(() => _markers = newMarkers);
  }

  Future<void> _fitMapToPoints(List<LatLng> points) async {
    if (points.isEmpty) return;
    try {
      final controller = await _mapCompleter.future;

      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLng = points.first.longitude;
      double maxLng = points.first.longitude;

      for (final p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }

      final bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );

      controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 60));
    } catch (_) {}
  }

  // ── Driving Mode Implementation ───────────────────────────────────────────
  void _startDrivingMode(VisitSchedule schedule) async {
    setState(() => _isDrivingMode = true);

    // Initial camera zoom to driver perspective (tilted 45 degrees)
    final scheduleProvider = Provider.of<ScheduleProvider>(context, listen: false);
    final pos = _currentGpsPosition ?? scheduleProvider.currentPosition;

    if (pos != null) {
      _animateCameraToDriver(pos);
    }

    // Subscribe to live GPS stream
    _positionStreamSub?.cancel();
    _positionStreamSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // update every 5 meters moved
      ),
    ).listen((position) {
      if (!mounted) return;
      setState(() => _currentGpsPosition = position);
      _buildMarkers();
      _animateCameraToDriver(position);
    });

    AntdToast.show(
      'Mode Berkendara Aktif: Menuju ${schedule.storeName}',
      position: AntdToastPosition.bottom,
      toast: const AntdToast(type: AntdToastType.success),
    );
  }

  void _stopDrivingMode() {
    _positionStreamSub?.cancel();
    _positionStreamSub = null;
    if (_isDrivingMode) {
      setState(() => _isDrivingMode = false);
    }
  }

  Future<void> _animateCameraToDriver(Position position) async {
    try {
      final controller = await _mapCompleter.future;
      controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(position.latitude, position.longitude),
            zoom: 17.5,
            tilt: 45.0,
            bearing: position.heading,
          ),
        ),
      );
    } catch (_) {}
  }

  // Launch official Google Maps App for Voice Turn-by-Turn Spoken Guidance
  Future<void> _launchExternalGoogleMaps(VisitSchedule schedule) async {
    if (schedule.storeLatitude == null || schedule.storeLongitude == null) {
      AntdToast.show(
        'Koordinat toko tidak ditemukan.',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
      return;
    }

    final lat = schedule.storeLatitude!;
    final lng = schedule.storeLongitude!;

    // Native Android Google Maps Turn-by-turn Navigation Intent
    final nativeNavUri = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
    final webUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=two-wheeler',
    );

    try {
      if (await canLaunchUrl(nativeNavUri)) {
        await launchUrl(nativeNavUri);
      } else {
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  void _proceedToCheckIn(VisitSchedule schedule) async {
    _stopDrivingMode();

    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    Store? store = storeProvider.stores.where((s) => s.id == schedule.storeId).firstOrNull;

    store ??= Store(
      id: schedule.storeId,
      name: schedule.storeName,
      address: schedule.storeAddress,
      latitude: schedule.storeLatitude,
      longitude: schedule.storeLongitude,
      phone: schedule.storePhone,
    );

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VisitFormScreen(store: store!)),
    );

    // Refresh schedule progress after check-in
    if (mounted) {
      final scheduleProvider = Provider.of<ScheduleProvider>(context, listen: false);
      await scheduleProvider.loadSchedules();
      if (_activeSchedule != null) {
        _loadRouteForSchedule(_activeSchedule!);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final scheduleProvider = Provider.of<ScheduleProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);
    final route = scheduleProvider.currentRoute;

    // Lookup store photo for the active schedule
    final activeStore = _activeSchedule != null
        ? storeProvider.stores.where((s) => s.id == _activeSchedule!.storeId).firstOrNull
        : null;

    final initialTarget = _activeSchedule?.storeLatitude != null
        ? LatLng(_activeSchedule!.storeLatitude!, _activeSchedule!.storeLongitude!)
        : (scheduleProvider.currentPosition != null
            ? LatLng(scheduleProvider.currentPosition!.latitude, scheduleProvider.currentPosition!.longitude)
            : const LatLng(-7.7956, 110.3695));

    final speedKmh = _currentGpsPosition != null && _currentGpsPosition!.speed > 0
        ? (_currentGpsPosition!.speed * 3.6).toStringAsFixed(0)
        : '0';

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          // Full screen in driving mode for maximum road view
          if (!_isDrivingMode)
            AntdNavBar(
              safeArea: AntdPosition.top,
              onBack: () => Navigator.of(context).maybePop(),
              backIcon: Navigator.of(context).canPop() ? const AntdIcon(icon: AntdIcons.left) : null,
              title: const Text('Rute Kunjungan & Navigasi'),
              right: AntdIcon(
                onTap: () async {
                  await scheduleProvider.loadSchedules(forceRefresh: true);
                  if (_activeSchedule != null) {
                    _loadRouteForSchedule(_activeSchedule!);
                  }
                },
                child: const Icon(Icons.refresh, color: Colors.white),
              ),
              style: const AntdNavBarStyle(
                bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
                titleStyle: AntdBoxStyle(
                  textStyle: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                ),
                backIconStyle: AntdIconStyle(color: Colors.white),
                rightExpanded: false,
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                // ── 1. EMBEDDED GOOGLE MAP ───────────────────────────────────
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: initialTarget,
                    zoom: 14,
                  ),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  polylines: _polylines,
                  markers: _markers,
                  onMapCreated: (ctrl) {
                    if (!_mapCompleter.isCompleted) {
                      _mapCompleter.complete(ctrl);
                    }
                  },
                ),

                // ── 2. TOP HUD: NORMAL MODE vs DRIVING MODE ──────────────────
                if (!_isDrivingMode)
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Column(
                      children: [
                        // Route Progress Badge
                        AntdBox(
                          style: AntdBoxStyle(
                            color: BaccoColors.primaryDark.withValues(alpha: 0.9),
                            radius: BorderRadius.circular(20),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shadows: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.route, color: Colors.amber, size: 16),
                              const SizedBox(width: 8),
                              Text(
                                'Rute Hari Ini: ${scheduleProvider.completedCount} dari ${scheduleProvider.totalCount} Toko Selesai',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Horizontal Stop Chips (#1, #2, #3...)
                        if (scheduleProvider.schedules.isNotEmpty)
                          SizedBox(
                            height: 38,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: scheduleProvider.schedules.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 6),
                              itemBuilder: (context, index) {
                                final s = scheduleProvider.schedules[index];
                                final isSelected = _activeSchedule?.id == s.id;
                                final isDone = s.isCompleted;

                                return Center(
                                  child: AntdTag(
                                    round: true,
                                    fill: isSelected ? AntdTagFill.solid : AntdTagFill.outline,
                                    color: isDone ? AntdColor.success : AntdColor.primary,
                                    onTap: () => _loadRouteForSchedule(s),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isDone ? Icons.check_circle : Icons.storefront,
                                          size: 14,
                                          color: isSelected ? Colors.white : (isDone ? Colors.green : BaccoColors.primary),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '#${s.sequence} ${s.storeName}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: isSelected ? Colors.white : Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  // ── DRIVING MODE TOP HUD (Green Navigation Banner) ─────────────
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 10,
                    left: 12,
                    right: 12,
                    child: AntdBox(
                      style: AntdBoxStyle(
                        color: const Color(0xFF1B5E20), // Dark Navigation Green
                        radius: BorderRadius.circular(16),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          AntdBox(
                            style: AntdBoxStyle(
                              color: Colors.white,
                              radius: BorderRadius.circular(20),
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                            ),
                            child: const Icon(Icons.navigation, color: Color(0xFF1B5E20), size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Stop #${_activeSchedule?.sequence ?? 1}',
                                      style: const TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _activeSchedule?.storeName ?? 'Toko Tujuan',
                                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  route != null
                                      ? '${route.formattedDuration} (${route.formattedDistance}) • $speedKmh km/h'
                                      : 'Mengikuti rute GPS • $speedKmh km/h',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          AntdIcon(
                            onTap: _stopDrivingMode,
                            child: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── 3. BOTTOM HUD (Normal Mode vs Driving Mode) ──────────────────
                if (_activeSchedule != null)
                  Positioned(
                    bottom: 16,
                    left: 14,
                    right: 14,
                    child: AntdBox(
                      style: AntdBoxStyle(
                        color: token.colorBgContainer,
                        radius: BorderRadius.circular(18),
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Hero cover banner if photo exists
                            if (activeStore?.photoUrl != null)
                              Stack(
                                children: [
                                  Image.network(
                                    activeStore!.photoUrl!,
                                    height: 120,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    cacheWidth: 800,
                                    filterQuality: FilterQuality.low,
                                    loadingBuilder: (ctx, child, progress) {
                                      if (progress == null) return child;
                                      return AntdBox(
                                        style: AntdBoxStyle(
                                          color: Colors.brown.shade50,
                                          height: 120,
                                          width: double.infinity,
                                        ),
                                        child: const Center(
                                          child: AntdLoading(circular: true, size: 20),
                                        ),
                                      );
                                    },
                                    errorBuilder: (ctx, obj, e) => const SizedBox.shrink(),
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.black.withValues(alpha: 0.35),
                                            Colors.transparent,
                                            Colors.black.withValues(alpha: 0.8),
                                          ],
                                          stops: const [0.0, 0.4, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    left: 10,
                                    right: 10,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        AntdBox(
                                          style: AntdBoxStyle(
                                            color: Colors.black.withValues(alpha: 0.65),
                                            radius: BorderRadius.circular(8),
                                            border: Border.all(color: Colors.white24),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          ),
                                          child: Text(
                                            'Stop #${_activeSchedule!.sequence}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        if (_activeSchedule!.isCompleted)
                                          AntdTag(
                                            color: AntdColor.success,
                                            fill: AntdTagFill.solid,
                                            child: const Text(
                                              'Selesai ✅',
                                              style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 8,
                                    left: 12,
                                    right: 12,
                                    child: Text(
                                      _activeSchedule!.storeName,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
                                        ],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),

                            Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (activeStore?.photoUrl == null) ...[
                                    // Header Row when no photo
                                    Row(
                                      children: [
                                        AntdBox(
                                          style: AntdBoxStyle(
                                            color: _activeSchedule!.isCompleted
                                                ? Colors.green.shade50
                                                : Colors.brown.shade50,
                                            radius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: _activeSchedule!.isCompleted
                                                  ? Colors.green.shade300
                                                  : Colors.brown.shade300,
                                            ),
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          ),
                                          child: Text(
                                            'Stop #${_activeSchedule!.sequence}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: _activeSchedule!.isCompleted
                                                  ? Colors.green.shade900
                                                  : Colors.brown.shade900,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _activeSchedule!.storeName,
                                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (_activeSchedule!.isCompleted)
                                          AntdTag(
                                            color: AntdColor.success,
                                            fill: AntdTagFill.solid,
                                            child: const Text('Selesai ✅', style: TextStyle(fontSize: 11)),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                  ],

                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const AntdIcon(child: Icon(Icons.location_on_outlined, size: 15, color: Colors.black54)),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _activeSchedule!.storeAddress,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  // Routes API Info Badge (Distance & Travel Time)
                                  if (scheduleProvider.isLoadingRoute)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 6),
                                      child: Row(
                                        children: [
                                          AntdLoading(circular: true, size: 14),
                                          SizedBox(width: 8),
                                          Text('Menghitung rute tercepat via Routes API...', style: TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                    )
                                  else if (route != null)
                                    AntdBox(
                                      style: AntdBoxStyle(
                                        color: Colors.blue.shade50,
                                        radius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.blue.shade200),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.two_wheeler, size: 20, color: Colors.blue),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${route.formattedDuration} (${route.formattedDistance})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: Colors.blue.shade900,
                                            ),
                                          ),
                                          const Spacer(),
                                          const Text(
                                            'Google Routes API',
                                            style: TextStyle(fontSize: 10, color: Colors.blueGrey),
                                          ),
                                        ],
                                      ),
                                    )
                                  else if (_activeSchedule!.distanceFormatted.isNotEmpty)
                                    Text(
                                      'Jarak Garis Lurus: ${_activeSchedule!.distanceFormatted}',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                                    ),

                                  const SizedBox(height: 14),

                                  // ── PRIMARY ACTION BUTTONS ────────────────────────────
                                  if (!_isDrivingMode) ...[
                                    // BUTTON 1: MULAI BERKENDARA (START DRIVING)
                                    AntdButton(
                                      block: true,
                                      color: AntdColor.success,
                                      onTap: () => _startDrivingMode(_activeSchedule!),
                                      icon: const AntdIcon(child: Icon(Icons.navigation_rounded, size: 22, color: Colors.white)),
                                      child: const Text(
                                        'MULAI BERKENDARA (START DRIVING)',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),

                                    Row(
                                      children: [
                                        // External Google Maps Voice Turn-by-Turn
                                        Expanded(
                                          child: AntdButton(
                                            fill: AntdButtonFill.outline,
                                            color: AntdColor.info,
                                            onTap: () => _launchExternalGoogleMaps(_activeSchedule!),
                                            icon: const AntdIcon(child: Icon(Icons.directions, size: 16, color: Colors.blue)),
                                            child: const Text('Buka Google Maps', style: TextStyle(fontSize: 12)),
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Check-in Photo Button
                                        Expanded(
                                          child: AntdButton(
                                            color: _activeSchedule!.isCompleted ? AntdColor.success : AntdColor.primary,
                                            onTap: () => _proceedToCheckIn(_activeSchedule!),
                                            icon: AntdIcon(
                                              child: Icon(
                                                _activeSchedule!.isCompleted ? Icons.check : Icons.camera_alt,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                            ),
                                            child: Text(
                                              _activeSchedule!.isCompleted ? 'Foto Ulang' : 'Check-In Foto',
                                              style: const TextStyle(fontSize: 12, color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    // IN DRIVING MODE BUTTONS:
                                    AntdButton(
                                      block: true,
                                      color: AntdColor.primary,
                                      onTap: () => _proceedToCheckIn(_activeSchedule!),
                                      icon: const AntdIcon(child: Icon(Icons.camera_alt, size: 20, color: Colors.white)),
                                      child: const Text(
                                        'TIBA DI LOKASI & CHECK-IN FOTO',
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(height: 8),

                                    AntdButton(
                                      block: true,
                                      fill: AntdButtonFill.outline,
                                      color: AntdColor.info,
                                      onTap: () => _launchExternalGoogleMaps(_activeSchedule!),
                                      icon: const AntdIcon(child: Icon(Icons.directions, size: 16, color: Colors.blue)),
                                      child: const Text('Buka Panduan Suara Google Maps', style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
