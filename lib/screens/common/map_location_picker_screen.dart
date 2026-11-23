import 'dart:async';

import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../config/antd_app_theme.dart';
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
  final AntdInputController _searchController = AntdInputController();

  late LatLng _currentLocation;
  LatLng? _lastCameraTarget;
  LatLng? _skipIdleFor;
  Timer? _geocodeDebounce;
  String _currentAddress = 'Mengambil alamat...';
  bool _isLoadingAddress = false;
  List<GoogleMapLocationResult> _searchResults = [];
  bool _isSearching = false;
  String? _addressError;
  String? _searchError;
  Timer? _searchDebounce;
  MapType _currentMapType = MapType.normal;

  @override
  void initState() {
    super.initState();
    _currentLocation = LatLng(
      widget.initialLat ?? GoogleMapsConfig.defaultLat,
      widget.initialLng ?? GoogleMapsConfig.defaultLng,
    );
    // Posisi awal peta sama dengan lokasi ini, jadi idle pertama tidak perlu
    // memanggil geocoding ulang.
    _skipIdleFor = _currentLocation;

    if (widget.initialAddress != null && widget.initialAddress!.isNotEmpty) {
      _currentAddress = widget.initialAddress!;
    } else {
      _fetchAddressForLocation(_currentLocation);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    _geocodeDebounce?.cancel();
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

  /// Menyimpan posisi kamera terakhir; nilainya dipakai saat peta berhenti.
  void _onCameraMove(CameraPosition position) {
    _lastCameraTarget = position.target;
  }

  /// Peta berhenti digeser: titik paling tengah layar menjadi lokasi terpilih,
  /// karena pin selalu ditempel di tengah peta.
  void _onCameraIdle() {
    final target = _lastCameraTarget;
    if (target == null) return;

    // Koordinat ini sudah punya alamat (dari hasil search / ketukan peta),
    // jadi tidak perlu memanggil geocoding lagi.
    final skipFor = _skipIdleFor;
    if (skipFor != null &&
        (skipFor.latitude - target.latitude).abs() < 1e-6 &&
        (skipFor.longitude - target.longitude).abs() < 1e-6) {
      _skipIdleFor = null;
      return;
    }

    // Debounce agar tidak memanggil geocoding berkali-kali saat peta berhenti.
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _currentLocation = target);
      _fetchAddressForLocation(target);
    });
  }

  /// Menggeser kamera secara programatik (hasil search / ketukan peta).
  Future<void> _moveCameraTo(LatLng position, {double? zoom}) async {
    _skipIdleFor = position;
    final controller = await _controllerCompleter.future;
    if (zoom != null) {
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: position, zoom: zoom),
        ),
      );
    } else {
      await controller.animateCamera(CameraUpdate.newLatLng(position));
    }
  }

  void _onMapTapped(LatLng position) {
    setState(() => _currentLocation = position);
    _fetchAddressForLocation(position);
    _moveCameraTo(position);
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

  void _selectSearchResult(GoogleMapLocationResult result) {
    _searchController.text = result.formattedAddress;
    setState(() {
      _currentLocation = LatLng(result.latitude, result.longitude);
      _currentAddress = result.formattedAddress;
      _searchResults = [];
      _searchError = null;
      _addressError = null;
    });

    _moveCameraTo(_currentLocation, zoom: 17);
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          AntdNavBar(
            safeArea: AntdPosition.top,
            onBack: () => Navigator.of(context).maybePop(),
            backIcon: const AntdIcon(icon: AntdIcons.left),
            title: const Text('Tentukan Lokasi di Peta'),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
            ),
            right: AntdIcon(
              onTap: () {
                setState(() {
                  _currentMapType = _currentMapType == MapType.normal
                      ? MapType.hybrid
                      : MapType.normal;
                });
              },
              child: Icon(
                _currentMapType == MapType.normal
                    ? Icons.satellite_alt
                    : Icons.map,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                // Google Map View
                GoogleMap(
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
                  onTap: _onMapTapped,
                  onCameraMove: _onCameraMove,
                  onCameraIdle: _onCameraIdle,
                ),

                // Pin terpusat: ujung pin menempel tepat di tengah peta,
                // sehingga menggeser peta = menggeser pin.
                Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.center,
                      child: Transform.translate(
                        offset: const Offset(0, -22),
                        child: const Icon(
                          Icons.location_on,
                          size: 44,
                          color: Color(0xFFD32F2F),
                          shadows: [
                            Shadow(color: Colors.black38, blurRadius: 6),
                          ],
                        ),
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
                      AntdBox(
                        style: AntdBoxStyle(
                          color: token.colorBgContainer,
                          radius: BorderRadius.circular(12),
                          shadows: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: AntdInput(
                          controller: _searchController,
                          placeholder: const Text(
                            'Cari alamat, nama jalan, atau daerah...',
                          ),
                          prefix: const AntdIcon(
                            icon: AntdIcons.search,
                            style: AntdIconStyle(color: BaccoColors.primary),
                          ),
                          onChange: (val) => _onSearchChanged(val ?? ''),
                          onClear: () {
                            _searchController.clear();
                            setState(() => _searchResults = []);
                          },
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
                              AntdLoading(circular: true, size: 16),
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
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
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
                            separatorBuilder: (_, _) => const AntdDivider(),
                            itemBuilder: (context, index) {
                              final item = _searchResults[index];
                              return AntdBox(
                                onTap: () => _selectSearchResult(item),
                                style: const AntdBoxStyle(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const AntdIcon(
                                      icon: AntdIcons.location,
                                      style: AntdIconStyle(
                                        color: BaccoColors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.formattedAddress,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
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
                  child: AntdBox(
                    style: AntdBoxStyle(
                      color: token.colorBgContainer,
                      radius: BorderRadius.circular(16),
                      shadows: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AntdBox(
                                style: AntdBoxStyle(
                                  color: Colors.brown.shade100,
                                  radius: BorderRadius.circular(18),
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                ),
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
                                          AntdLoading(
                                            circular: true,
                                            size: 12,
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
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 12,
                                color: Colors.black45,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Geser peta untuk memindahkan pin, atau ketuk lokasi di peta.',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.black45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          AntdButton(
                            block: true,
                            icon: const AntdIcon(icon: AntdIcons.checkCircle),
                            onTap: () {
                              Navigator.pop(
                                context,
                                GoogleMapLocationResult(
                                  latitude: _currentLocation.latitude,
                                  longitude: _currentLocation.longitude,
                                  formattedAddress: _currentAddress,
                                ),
                              );
                            },
                            child: const Text(
                              'PILIH & GUNAKAN LOKASI INI',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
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
