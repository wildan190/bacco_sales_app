import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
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

class _RouteNavigationScreenState extends State<RouteNavigationScreen>
    with WidgetsBindingObserver {
  final Completer<GoogleMapController> _mapCompleter = Completer();
  // Stable key — prevents RenderPointerListener assertion on setState rebuilds
  final _mapKey = GlobalKey();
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
    WidgetsBinding.instance.addObserver(this);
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Auto-stop GPS stream when app is minimized, screen off, or in background to save battery & prevent overheating
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _stopDrivingMode();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
        distanceFilter: 10, // update every 10 meters moved to optimize battery & prevent overheating
      ),
    ).listen((position) {
      if (!mounted) return;
      setState(() => _currentGpsPosition = position);
      _buildMarkers();
      _animateCameraToDriver(position);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.navigation, color: Colors.amber),
            const SizedBox(width: 10),
            Expanded(child: Text('Mode Berkendara Aktif: Menuju ${schedule.storeName}')),
          ],
        ),
        backgroundColor: Colors.brown.shade900,
        duration: const Duration(seconds: 3),
      ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Koordinat toko tidak ditemukan.')),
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
      appBar: _isDrivingMode
          ? null // Full screen in driving mode for maximum road view
          : AppBar(
              title: const Text('Rute Kunjungan & Navigasi'),
              backgroundColor: Colors.brown.shade800,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Update Rute & GPS',
                  onPressed: () async {
                    await scheduleProvider.loadSchedules(forceRefresh: true);
                    if (_activeSchedule != null) {
                      _loadRouteForSchedule(_activeSchedule!);
                    }
                  },
                ),
              ],
            ),
      body: Stack(
        children: [
          // ── 1. EMBEDDED GOOGLE MAP ───────────────────────────────────────
          RepaintBoundary(
            key: _mapKey,
            child: GoogleMap(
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
          ),

          // ── 2. TOP HUD: NORMAL MODE vs DRIVING MODE ──────────────────────
          if (!_isDrivingMode)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Column(
                children: [
                  // Route Progress Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade900.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        const Icon(Icons.route, color: Colors.amber, size: 16),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Rute Hari Ini: ${scheduleProvider.completedCount} dari ${scheduleProvider.totalCount} Toko Selesai',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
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

                          return ChoiceChip(
                            selected: isSelected,
                            avatar: Icon(
                              isDone ? Icons.check_circle : Icons.storefront,
                              size: 14,
                              color: isSelected ? Colors.white : (isDone ? Colors.green : Colors.brown),
                            ),
                            label: Text(
                              '#${s.sequence} ${s.storeName}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.white : Colors.black87,
                              ),
                            ),
                            selectedColor: isDone ? Colors.green.shade800 : Colors.brown.shade800,
                            backgroundColor: Colors.white.withValues(alpha: 0.95),
                            onSelected: (_) => _loadRouteForSchedule(s),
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
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20), // Dark Navigation Green
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Colors.white,
                      radius: 20,
                      child: Icon(Icons.navigation, color: Color(0xFF1B5E20), size: 24),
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
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: 'Keluar Mode Berkendara',
                      onPressed: _stopDrivingMode,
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
              child: Card(
                elevation: 8,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                              return Container(
                                height: 120,
                                color: Colors.brown.shade50,
                                child: const Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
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
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.white24),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade700,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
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
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Stop badge
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _activeSchedule!.isCompleted
                                        ? Colors.green.shade50
                                        : Colors.brown.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: _activeSchedule!.isCompleted
                                          ? Colors.green.shade300
                                          : Colors.brown.shade300,
                                    ),
                                  ),
                                  child: Text(
                                    '#${_activeSchedule!.sequence}',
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
                                // Nama toko
                                Expanded(
                                  child: Text(
                                    _activeSchedule!.storeName,
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                                if (_activeSchedule!.isCompleted) ...[ 
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Colors.green.shade300),
                                    ),
                                    child: Text(
                                      'Selesai ✅',
                                      style: TextStyle(fontSize: 11, color: Colors.green.shade800, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],

                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_outlined, size: 15, color: Colors.black54),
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
                              SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                              SizedBox(width: 8),
                              Text('Menghitung rute tercepat via Routes API...', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        )
                      else if (route != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.blue.shade200),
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
                        ElevatedButton.icon(
                          icon: const Icon(Icons.navigation_rounded, size: 22),
                          label: const Text(
                            'MULAI BERKENDARA (START DRIVING)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E20), // Emerald Navigation Green
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 3,
                          ),
                          onPressed: () => _startDrivingMode(_activeSchedule!),
                        ),
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            // External Google Maps Voice Turn-by-Turn
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.directions, size: 16, color: Colors.blue),
                                label: const Text('Buka Google Maps', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _launchExternalGoogleMaps(_activeSchedule!),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Check-in Photo Button
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: Icon(_activeSchedule!.isCompleted ? Icons.check : Icons.camera_alt, size: 16),
                                label: Text(
                                  _activeSchedule!.isCompleted ? 'Foto Ulang' : 'Check-In Foto',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _activeSchedule!.isCompleted
                                      ? Colors.green.shade800
                                      : Colors.brown.shade800,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _proceedToCheckIn(_activeSchedule!),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // IN DRIVING MODE BUTTONS:
                        ElevatedButton.icon(
                          icon: const Icon(Icons.camera_alt, size: 20),
                          label: const Text(
                            'TIBA DI LOKASI & CHECK-IN FOTO',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.brown.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => _proceedToCheckIn(_activeSchedule!),
                        ),
                        const SizedBox(height: 8),

                        OutlinedButton.icon(
                          icon: const Icon(Icons.directions, size: 16, color: Colors.blue),
                          label: const Text('Buka Panduan Suara Google Maps', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _launchExternalGoogleMaps(_activeSchedule!),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
}
