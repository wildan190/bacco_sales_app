import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../config/google_maps_config.dart';
import '../../services/google_maps_service.dart';

class MapLocationPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;

  const MapLocationPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
  });

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final GoogleMapsService _mapsService = GoogleMapsService();
  final Completer<GoogleMapController> _controllerCompleter = Completer();
  final TextEditingController _searchController = TextEditingController();
  // Stable key — prevents RenderPointerListener assertion on setState rebuilds
  final _mapKey = GlobalKey();

  late LatLng _currentLocation;
  String _currentAddress = 'Mengambil alamat...';
  bool _isLoadingAddress = false;
  bool _skipNextGeocodeOnCameraIdle = true;
  List<GoogleMapLocationResult> _searchResults = [];
  bool _isSearching = false;
  String? _addressError;
  String? _searchError;
  Timer? _mapIdleTimer;
  Timer? _searchDebounce;
  MapType _currentMapType = MapType.normal;
  bool _isLocatingGps = false;

  @override
  void initState() {
    super.initState();
    _currentLocation = LatLng(
      widget.initialLat ?? GoogleMapsConfig.defaultLat,
      widget.initialLng ?? GoogleMapsConfig.defaultLng,
    );

    if (widget.initialAddress != null && widget.initialAddress!.isNotEmpty) {
      _currentAddress = widget.initialAddress!;
    } else if (widget.initialLat == null && widget.initialLng == null) {
      // Tidak ada koordinat awal → langsung jump ke GPS
      _goToMyLocation(initialLoad: true);
    } else {
      _fetchAddressForLocation(_currentLocation);
    }
  }

  /// Ambil posisi GPS → animasi kamera → reverse geocode
  Future<void> _goToMyLocation({bool initialLoad = false}) async {
    if (!mounted) return;
    setState(() => _isLocatingGps = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        if (mounted && !initialLoad) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin lokasi ditolak. Aktifkan di pengaturan.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        if (initialLoad) _fetchAddressForLocation(_currentLocation);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      final gpsLatLng = LatLng(pos.latitude, pos.longitude);
      setState(() => _currentLocation = gpsLatLng);

      if (_controllerCompleter.isCompleted) {
        final controller = await _controllerCompleter.future;
        _skipNextGeocodeOnCameraIdle = true;
        controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: gpsLatLng, zoom: 17),
          ),
        );
      }
      await _fetchAddressForLocation(gpsLatLng);
    } catch (_) {
      if (mounted && !initialLoad) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mendapatkan lokasi GPS.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      if (initialLoad) _fetchAddressForLocation(_currentLocation);
    } finally {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapIdleTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _fetchAddressForLocation(LatLng loc) async {
    if (!mounted) return;
    setState(() {
      _isLoadingAddress = true;
      _addressError = null;
    });
    try {
      final address = await _mapsService.reverseGeocode(
        loc.latitude,
        loc.longitude,
      );
      if (!mounted) return;
      setState(() {
        _currentAddress = address;
        if (address.isEmpty) _addressError = 'Alamat tidak ditemukan.';
      });
    } on GoogleMapsServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _currentAddress = '';
        _addressError = error.message;
      });
    } finally {
      if (mounted) setState(() => _isLoadingAddress = false);
    }
  }

  void _onCameraMove(CameraPosition position) {
    _currentLocation = position.target;
  }

  void _onCameraIdle() {
    if (_skipNextGeocodeOnCameraIdle) {
      _skipNextGeocodeOnCameraIdle = false;
      return;
    }
    _mapIdleTimer?.cancel();
    _mapIdleTimer = Timer(const Duration(milliseconds: 700), () {
      _fetchAddressForLocation(_currentLocation);
    });
  }

  void _onMapTapped(LatLng position) async {
    setState(() {
      _currentLocation = position;
    });
    final controller = await _controllerCompleter.future;
    controller.animateCamera(CameraUpdate.newLatLng(position));
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    final normalizedQuery = query.trim();
    if (normalizedQuery.length < 3) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _searchError = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 700), () async {
      try {
        final results = await _mapsService.searchPlaces(normalizedQuery);
        if (!mounted || _searchController.text.trim() != normalizedQuery) {
          return;
        }
        setState(() {
          _searchResults = results;
          _searchError = results.isEmpty
              ? 'Tempat tidak ditemukan. Coba kata kunci lain.'
              : null;
        });
      } on GoogleMapsServiceException catch (error) {
        if (!mounted || _searchController.text.trim() != normalizedQuery) {
          return;
        }
        setState(() {
          _searchResults = [];
          _searchError = error.message;
        });
      } finally {
        if (mounted && _searchController.text.trim() == normalizedQuery) {
          setState(() => _isSearching = false);
        }
      }
    });
  }

  void _selectSearchResult(GoogleMapLocationResult result) async {
    _searchController.text = result.formattedAddress;
    setState(() {
      _currentLocation = LatLng(result.latitude, result.longitude);
      _currentAddress = result.formattedAddress;
      _searchResults = [];
      _searchError = null;
      _addressError = null;
    });

    final controller = await _controllerCompleter.future;
    _skipNextGeocodeOnCameraIdle = true;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _currentLocation, zoom: 17),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tentukan Lokasi di Peta'),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(
              _currentMapType == MapType.normal
                  ? Icons.satellite_alt
                  : Icons.map,
            ),
            tooltip: 'Ganti Tampilan Peta',
            onPressed: () {
              setState(() {
                _currentMapType = _currentMapType == MapType.normal
                    ? MapType.hybrid
                    : MapType.normal;
              });
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Google Map View
          RepaintBoundary(
            key: _mapKey,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _currentLocation,
                zoom: GoogleMapsConfig.defaultZoom,
              ),
              mapType: _currentMapType,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (controller) {
                if (!_controllerCompleter.isCompleted) {
                  _controllerCompleter.complete(controller);
                }
              },
              onCameraMove: _onCameraMove,
              onCameraIdle: _onCameraIdle,
              onTap: _onMapTapped,
            ),
          ),

          // Center Pin Marker
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 38.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade900,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: const Text(
                      'Geser peta untuk sesuaikan',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(Icons.location_on, size: 48, color: Colors.red.shade700),
                ],
              ),
            ),
          ),

          // Tombol GPS — pojok kanan tengah-bawah
          Positioned(
            right: 14,
            bottom: 160,
            child: GestureDetector(
              onTap: _isLocatingGps ? null : () => _goToMyLocation(),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: _isLocatingGps
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.brown,
                        ),
                      )
                    : const Icon(
                        Icons.my_location,
                        size: 22,
                        color: Colors.brown,
                      ),
              ),
            ),
          ),

          // Search Autocomplete Bar
          Positioned(
            top: 12,
            left: 14,
            right: 14,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari alamat, nama jalan, atau daerah...',
                      prefixIcon: const Icon(Icons.search, color: Colors.brown),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchResults = []);
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: InputBorder.none,
                    ),
                    onChanged: _onSearchChanged,
                  ),
                ),
                if (_isSearching)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Mencari di Google Maps...',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (_searchError != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _searchError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _searchResults[index];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on_outlined,
                            color: Colors.brown,
                          ),
                          title: Text(
                            item.formattedAddress,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onTap: () => _selectSearchResult(item),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Bottom Sheet: Selected Address & Confirm Button
          Positioned(
            left: 14,
            right: 14,
            bottom: 20,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(16),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.brown.shade100,
                          radius: 18,
                          child: Icon(
                            Icons.storefront,
                            color: Colors.brown.shade900,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Alamat Lokasi Terpilih:',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (_isLoadingAddress)
                                const Row(
                                  children: [
                                    SizedBox(
                                      height: 12,
                                      width: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Mendeteksi alamat dari peta...',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  _currentAddress.isEmpty
                                      ? (_addressError ??
                                            'Alamat tidak ditemukan.')
                                      : _currentAddress,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _currentAddress.isEmpty
                                        ? Colors.red
                                        : Colors.black,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.check_circle),
                      label: const Text(
                        'PILIH & GUNAKAN LOKASI INI',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(
                          context,
                          GoogleMapLocationResult(
                            latitude: _currentLocation.latitude,
                            longitude: _currentLocation.longitude,
                            formattedAddress: _currentAddress,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
