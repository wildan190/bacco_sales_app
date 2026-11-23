import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/google_maps_config.dart';
import '../../models/store.dart';
import '../../providers/store_provider.dart';
import '../../services/api_service.dart';
import '../../services/google_maps_service.dart';

class StoreFormScreen extends StatefulWidget {
  final Store? storeToEdit;

  const StoreFormScreen({super.key, this.storeToEdit});

  @override
  State<StoreFormScreen> createState() => _StoreFormScreenState();
}

class _StoreFormScreenState extends State<StoreFormScreen> {
  final _formKey = GlobalKey<FormState>();
  // Stable key — prevents RenderObject detach error on setState rebuilds
  final _mapKey = GlobalKey();
  final _nameController = TextEditingController();
  final _ownerController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _notesController = TextEditingController();
  final _searchController = TextEditingController();

  final GoogleMapsService _mapsService = GoogleMapsService();
  final Completer<GoogleMapController> _mapCompleter = Completer();
  final ApiService _apiService = ApiService();
  final ImagePicker _imagePicker = ImagePicker();

  late LatLng _selectedLocation;
  bool _isLoadingAddress = false;
  bool _isSaving = false;
  bool _skipNextGeocodeOnCameraIdle = true;
  List<GoogleMapLocationResult> _searchResults = [];
  bool _isSearching = false;
  String? _addressError;
  String? _searchError;
  Timer? _mapIdleTimer;
  Timer? _searchDebounce;

  bool _isLocatingGps = false;

  List<Map<String, dynamic>> _salesUsers = [];
  bool _isLoadingSales = false;
  int? _selectedSalesId;
  DateTime _scheduledDate = DateTime.now();
  bool _isDaily = true;

  File? _storeImageFile;
  String? _existingPhotoUrl;

  @override
  void initState() {
    super.initState();
    _loadSalesUsers();
    if (widget.storeToEdit != null) {
      final s = widget.storeToEdit!;
      _nameController.text = s.name;
      _ownerController.text = s.ownerName ?? '';
      _phoneController.text = s.phone ?? '';
      _addressController.text = s.address;
      _notesController.text = s.notes ?? '';
      _selectedSalesId = s.assignedSalesId;
      _isDaily = (s.scheduleFrequency == 'daily');
      _existingPhotoUrl = s.photoUrl;
      _selectedLocation = LatLng(
        s.latitude ?? GoogleMapsConfig.defaultLat,
        s.longitude ?? GoogleMapsConfig.defaultLng,
      );
    } else {
      _selectedLocation = const LatLng(
        GoogleMapsConfig.defaultLat,
        GoogleMapsConfig.defaultLng,
      );
      // Langsung jump ke posisi GPS user saat tambah toko baru
      _goToMyLocation(initialLoad: true);
    }
  }

  /// Ambil posisi GPS → pindah kamera → reverse geocode alamat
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
        if (initialLoad) _fetchAddressForLocation(_selectedLocation);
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
      setState(() => _selectedLocation = gpsLatLng);

      // Kalau map sudah siap, animasikan kamera ke GPS
      if (_mapCompleter.isCompleted) {
        final controller = await _mapCompleter.future;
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
      if (initialLoad) _fetchAddressForLocation(_selectedLocation);
    } finally {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  Future<void> _loadSalesUsers() async {
    setState(() => _isLoadingSales = true);
    try {
      final list = await _apiService.getSalesDropdown();
      if (!mounted) return;
      setState(() {
        _salesUsers = List<Map<String, dynamic>>.from(list);
        _isLoadingSales = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingSales = false);
    }
  }

  Future<void> _pickScheduledDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Pilih Tanggal Mulai Kunjungan',
      confirmText: 'PILIH',
      cancelText: 'BATAL',
    );
    if (picked != null && mounted) {
      setState(() => _scheduledDate = picked);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ownerController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _searchController.dispose();
    _mapIdleTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickStoreImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 65,
      );
      if (picked != null && mounted) {
        setState(() => _storeImageFile = File(picked.path));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memilih gambar.')),
        );
      }
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Ambil Foto dari Kamera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickStoreImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _pickStoreImage(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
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
        _addressController.text = address;
        if (address.isEmpty) {
          _addressError = 'Alamat tidak ditemukan. Cari tempat atau masukkan alamat manual.';
        }
      });
    } on GoogleMapsServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _addressController.clear();
        _addressError = error.message;
      });
    } finally {
      if (mounted) setState(() => _isLoadingAddress = false);
    }
  }

  void _onCameraMove(CameraPosition position) {
    _selectedLocation = position.target;
  }

  void _onCameraIdle() {
    if (_skipNextGeocodeOnCameraIdle) {
      _skipNextGeocodeOnCameraIdle = false;
      return;
    }
    _mapIdleTimer?.cancel();
    _mapIdleTimer = Timer(const Duration(milliseconds: 700), () {
      _fetchAddressForLocation(_selectedLocation);
    });
  }

  void _onMapTapped(LatLng position) async {
    setState(() => _selectedLocation = position);
    final controller = await _mapCompleter.future;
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
      _selectedLocation = LatLng(result.latitude, result.longitude);
      _addressController.text = result.formattedAddress;
      _searchResults = [];
      _searchError = null;
      _addressError = null;
    });

    final controller = await _mapCompleter.future;
    _skipNextGeocodeOnCameraIdle = true;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _selectedLocation, zoom: 17),
      ),
    );
  }

  Future<void> _saveStore() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);

    final scheduledDateStr =
        '${_scheduledDate.year}-${_scheduledDate.month.toString().padLeft(2, '0')}-${_scheduledDate.day.toString().padLeft(2, '0')}';

    bool success;
    if (widget.storeToEdit != null) {
      // Edit mode — use updateStore
      final data = <String, dynamic>{
        'name': _nameController.text.trim(),
        'owner_name': _ownerController.text.trim().isNotEmpty ? _ownerController.text.trim() : null,
        'phone': _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
        'address': _addressController.text.trim(),
        'latitude': _selectedLocation.latitude,
        'longitude': _selectedLocation.longitude,
        'notes': _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
        'assigned_sales_id': _selectedSalesId,
        'is_daily': _selectedSalesId != null ? _isDaily : false,
        'schedule_visit': _selectedSalesId != null,
        'scheduled_date': scheduledDateStr,
        'schedule_days': 30,
        'schedule_notes': _isDaily ? 'Kunjungan rutin harian' : null,
      };
      success = await storeProvider.updateStore(
        storeId: widget.storeToEdit!.id,
        data: data,
        photoFile: _storeImageFile,
      );
    } else {
      success = await storeProvider.createStore(
        name: _nameController.text.trim(),
        ownerName: _ownerController.text.trim().isNotEmpty ? _ownerController.text.trim() : null,
        phone: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
        address: _addressController.text.trim(),
        latitude: _selectedLocation.latitude,
        longitude: _selectedLocation.longitude,
        notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
        photoFile: _storeImageFile,
        assignedSalesId: _selectedSalesId,
        scheduleVisit: _selectedSalesId != null,
        scheduledDate: scheduledDateStr,
        isDaily: _selectedSalesId != null ? _isDaily : false,
        scheduleDays: 30,
        scheduleNotes: _isDaily ? 'Kunjungan rutin harian' : null,
      );
    }

    setState(() => _isSaving = false);

    if (success && mounted) {
      final msg = _selectedSalesId != null && _isDaily
          ? 'Toko berhasil disimpan & dijadwalkan harian ke sales!'
          : 'Toko berhasil disimpan!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(storeProvider.errorMessage ?? 'Gagal menyimpan toko.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.storeToEdit == null
              ? 'Input Lokasi Toko Baru'
              : 'Edit Lokasi Toko',
        ),
        backgroundColor: Colors.brown.shade900,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // EMBEDDED GOOGLE MAP SECTION (Right inside the screen)
            // Stable RepaintBoundary key prevents RenderPointerListener assertion
            // when setState is called while GoogleMap's gesture layer is attached
            RepaintBoundary(
              key: _mapKey,
              child: SizedBox(
                height: 250,
                child: Stack(
                  children: [
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: _selectedLocation,
                        zoom: 15,
                      ),
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    onMapCreated: (ctrl) {
                      if (!_mapCompleter.isCompleted) {
                        _mapCompleter.complete(ctrl);
                      }
                    },
                    onCameraMove: _onCameraMove,
                    onCameraIdle: _onCameraIdle,
                    onTap: _onMapTapped,
                  ),

                  // Center Map Pin
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 30),
                      child: Icon(
                        Icons.location_on,
                        size: 44,
                        color: Colors.red,
                      ),
                    ),
                  ),

                   // Map instruction badge
                  Positioned(
                    bottom: 8,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.touch_app, size: 14, color: Colors.amber),
                          SizedBox(width: 4),
                          Text(
                            'Geser peta untuk sesuaikan titik',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Tombol GPS — kanan bawah peta
                  Positioned(
                    bottom: 8,
                    right: 12,
                    child: GestureDetector(
                      onTap: _isLocatingGps ? null : () => _goToMyLocation(),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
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
                                size: 20,
                                color: Colors.brown,
                              ),
                      ),
                    ),
                  ),

                  // Search Address in Map
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Cari tempat / jalan di Google Maps...',
                              hintStyle: const TextStyle(fontSize: 12),
                              prefixIcon: const Icon(
                                Icons.search,
                                size: 20,
                                color: Colors.brown,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchResults = []);
                                      },
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                              border: InputBorder.none,
                            ),
                            onChanged: _onSearchChanged,
                          ),
                        ),
                        if (_isSearching)
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.all(6),
                            color: Colors.white,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: 12,
                                  width: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Mencari di Google Maps...',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        if (_searchError != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.all(8),
                            color: Colors.white,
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
                            margin: const EdgeInsets.only(top: 2),
                            constraints: const BoxConstraints(maxHeight: 160),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              itemCount: _searchResults.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final item = _searchResults[index];
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.place,
                                    size: 16,
                                    color: Colors.brown,
                                  ),
                                  title: Text(
                                    item.formattedAddress,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onTap: () => _selectSearchResult(item),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ), // RepaintBoundary

            // FORM FIELDS SECTION
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'Nama Toko *',
                        prefixIcon: const Icon(Icons.storefront),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Nama toko wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _ownerController,
                            decoration: InputDecoration(
                              labelText: 'Nama Pemilik',
                              prefixIcon: const Icon(Icons.person_outline),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: 'Telepon',
                              prefixIcon: const Icon(Icons.phone_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Address Field (Auto updated by Google Maps)
                    TextFormField(
                      controller: _addressController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Alamat Toko *',
                        hintText: 'Contoh: Jl. Malioboro No. 10, Yogyakarta',
                        prefixIcon: const Icon(Icons.location_on_outlined),
                        errorText: _addressError,
                        suffixIcon: _isLoadingAddress
                            ? const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onChanged: (_) {
                        if (_addressError != null) {
                          setState(() => _addressError = null);
                        }
                      },
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Alamat toko wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _notesController,
                      decoration: InputDecoration(
                        labelText: 'Catatan Toko (Opsional)',
                        hintText:
                            'Contoh: Dekat pertigaan, langganan rokok linting',
                        prefixIcon: const Icon(Icons.note_alt_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── FOTO TOKO ─────────────────────────────────────────────
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50.withAlpha(180),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.store_rounded, color: Colors.blue.shade800, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Foto Toko',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Opsional',
                                  style: TextStyle(fontSize: 10, color: Colors.blue.shade800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Foto toko ditampilkan ke sales agar mudah dikenali saat kunjungan.',
                            style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
                          ),
                          const SizedBox(height: 10),
                          // Preview
                          if (_storeImageFile != null)
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    _storeImageFile!,
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _storeImageFile = null),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: const Icon(Icons.close, color: Colors.white, size: 16),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else if (_existingPhotoUrl != null)
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    _existingPhotoUrl!,
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (ctx, obj, e) => Container(
                                      height: 180,
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Center(child: Icon(Icons.broken_image_rounded, size: 48)),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _existingPhotoUrl = null),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: const Icon(Icons.close, color: Colors.white, size: 16),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            GestureDetector(
                              onTap: _showImageSourceSheet,
                              child: Container(
                                height: 120,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.blue.shade300,
                                    width: 1.5,
                                    style: BorderStyle.solid,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_a_photo_rounded, size: 36, color: Colors.blue.shade400),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Ketuk untuk tambah foto toko',
                                      style: TextStyle(color: Colors.blue.shade600, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (_storeImageFile != null || _existingPhotoUrl != null) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: const Text('Ganti Foto'),
                              onPressed: _showImageSourceSheet,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.blue.shade800,
                                side: BorderSide(color: Colors.blue.shade300),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── PENUGASAN SALES & PENJADWALAN KUNJUNGAN ─────────────
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.brown.shade50.withAlpha(150),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.brown.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.assignment_ind_rounded,
                                color: Colors.brown.shade800,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Penugasan Sales & Jadwal',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.brown.shade900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Dropdown Pilih Sales Rep
                          _isLoadingSales
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(8.0),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : DropdownButtonFormField<int?>(
                                  value: _selectedSalesId,
                                  decoration: InputDecoration(
                                    labelText: 'Tugaskan ke Sales (Opsional)',
                                    prefixIcon: const Icon(
                                      Icons.person_pin_circle_outlined,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    filled: true,
                                    fillColor: Colors.white,
                                    isDense: true,
                                  ),
                                  hint: const Text('-- Pilih Sales Rep --'),
                                  isExpanded: true,
                                  items: [
                                    const DropdownMenuItem<int?>(
                                      value: null,
                                      child: Text('Tidak ditugaskan (Bebas)'),
                                    ),
                                    ..._salesUsers.map(
                                      (u) => DropdownMenuItem<int?>(
                                        value: u['id'] as int?,
                                        child: Text(
                                          '${u['name']} (${u['email'] ?? "-"})',
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedSalesId = val;
                                    });
                                  },
                                ),

                          // Jika Sales dipilih, tampilkan opsi penjadwalan & frekuensi daily
                          if (_selectedSalesId != null) ...[
                            const SizedBox(height: 12),
                            // Tanggal Kunjungan Awal
                            InkWell(
                              onTap: _pickScheduledDate,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_month_rounded,
                                      color: Colors.brown.shade700,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tanggal Mulai Kunjungan',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        Text(
                                          '${_scheduledDate.day}/${_scheduledDate.month}/${_scheduledDate.year}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    Icon(
                                      Icons.edit_calendar_rounded,
                                      color: Colors.brown.shade600,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            // CHECKBOX FREKUENSI DAILY (HARIAN)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _isDaily
                                      ? Colors.green.shade400
                                      : Colors.grey.shade300,
                                  width: _isDaily ? 1.5 : 1,
                                ),
                              ),
                              child: CheckboxListTile(
                                value: _isDaily,
                                activeColor: Colors.brown.shade800,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                dense: true,
                                title: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'Jadwal Kunjungan Harian (Daily)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.green.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        'Rutin',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.green.shade800,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: const Text(
                                  'Cukup centang ini, toko otomatis dijadwalkan setiap hari untuk sales yang dipilih.',
                                  style: TextStyle(fontSize: 11),
                                ),
                                onChanged: (val) {
                                  setState(() => _isDaily = val ?? false);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Save Button
                    ElevatedButton.icon(
                      icon: const Icon(Icons.save),
                      label: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'SIMPAN LOKASI TOKO',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.brown.shade900,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isSaving ? null : _saveStore,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
