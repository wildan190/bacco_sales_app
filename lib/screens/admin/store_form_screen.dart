import 'dart:async';
import 'dart:io';

import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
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
  final _nameController = TextEditingController();
  final _ownerController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _notesController = TextEditingController();
  final _searchController = AntdInputController();

  final GoogleMapsService _mapsService = GoogleMapsService();
  final Completer<GoogleMapController> _mapCompleter = Completer();
  final ApiService _apiService = ApiService();
  final ImagePicker _imagePicker = ImagePicker();

  late LatLng _selectedLocation;
  LatLng? _lastCameraTarget;
  LatLng? _skipIdleFor;
  Timer? _geocodeDebounce;
  bool _isLoadingAddress = false;
  bool _isSaving = false;
  List<GoogleMapLocationResult> _searchResults = [];
  bool _isSearching = false;
  String? _addressError;
  String? _searchError;
  Timer? _searchDebounce;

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
      _fetchAddressForLocation(_selectedLocation);
    }
    // Posisi awal peta sama dengan lokasi ini, jadi idle pertama tidak perlu
    // memanggil geocoding ulang.
    _skipIdleFor = _selectedLocation;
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
    _searchDebounce?.cancel();
    _geocodeDebounce?.cancel();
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
        AntdToast.show(
          'Gagal memilih gambar.',
          position: AntdToastPosition.bottom,
          toast: const AntdToast(type: AntdToastType.fail),
        );
      }
    }
  }

  void _showImageSourceSheet() {
    AntdActionSheet.show(
      [
        AntdSheetAction(
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AntdIcon(icon: AntdIcons.camera),
              SizedBox(width: 8),
              Text('Ambil Foto dari Kamera'),
            ],
          ),
          onTap: (_) => _pickStoreImage(ImageSource.camera),
        ),
        AntdSheetAction(
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AntdIcon(icon: AntdIcons.pictures),
              SizedBox(width: 8),
              Text('Pilih dari Galeri'),
            ],
          ),
          onTap: (_) => _pickStoreImage(ImageSource.gallery),
        ),
      ],
      cancelText: const Text('Batal'),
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

  /// Menyimpan posisi kamera terakhir; nilainya dipakai saat peta berhenti.
  void _onCameraMove(CameraPosition position) {
    _lastCameraTarget = position.target;
  }

  /// Peta berhenti digeser: titik paling tengah layar menjadi lokasi toko,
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
      setState(() => _selectedLocation = target);
      _fetchAddressForLocation(target);
    });
  }

  /// Menggeser kamera secara programatik (hasil search / ketukan peta).
  Future<void> _moveCameraTo(LatLng position, {double? zoom}) async {
    _skipIdleFor = position;
    final controller = await _mapCompleter.future;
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
    setState(() => _selectedLocation = position);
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
      _selectedLocation = LatLng(result.latitude, result.longitude);
      _addressController.text = result.formattedAddress;
      _searchResults = [];
      _searchError = null;
      _addressError = null;
    });

    _moveCameraTo(_selectedLocation, zoom: 17);
  }

  String _selectedSalesLabel() {
    if (_selectedSalesId == null) return '-- Pilih Sales Rep --';
    for (final u in _salesUsers) {
      if (u['id'] == _selectedSalesId) {
        return '${u['name']} (${u['email'] ?? "-"})';
      }
    }
    return '-- Pilih Sales Rep --';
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
      AntdToast.show(
        msg,
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.success),
      );
      Navigator.pop(context);
    } else if (mounted) {
      AntdToast.show(
        storeProvider.errorMessage ?? 'Gagal menyimpan toko.',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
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
            backIcon: Navigator.of(context).canPop()
                ? const AntdIcon(icon: AntdIcons.left)
                : null,
            onBack: () => Navigator.of(context).maybePop(),
            title: Text(
              widget.storeToEdit == null
                  ? 'Input Lokasi Toko Baru'
                  : 'Edit Lokasi Toko',
            ),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
              rightExpanded: false,
            ),
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // EMBEDDED GOOGLE MAP SECTION (Right inside the screen)
                  SizedBox(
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
                                offset: const Offset(0, -21),
                                child: const Icon(
                                  Icons.location_on,
                                  size: 42,
                                  color: Color(0xFFD32F2F),
                                  shadows: [
                                    Shadow(
                                      color: Colors.black38,
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Map instruction badge
                        Positioned(
                          bottom: 8,
                          left: 12,
                          child: AntdBox(
                            style: AntdBoxStyle(
                              color: Colors.black.withValues(alpha: 0.65),
                              radius: BorderRadius.circular(16),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.pan_tool_alt,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Geser peta untuk atur titik toko',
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

                        // Search Address in Map
                        Positioned(
                          top: 10,
                          left: 10,
                          right: 10,
                          child: Column(
                            children: [
                              AntdBox(
                                style: AntdBoxStyle(
                                  color: Colors.white,
                                  radius: BorderRadius.circular(10),
                                  shadows: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.15,
                                      ),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                                child: AntdInput(
                                  controller: _searchController,
                                  placeholder: const Text(
                                    'Cari tempat / jalan di Google Maps...',
                                  ),
                                  prefix: const Padding(
                                    padding: EdgeInsets.only(left: 10),
                                    child: AntdIcon(
                                      icon: AntdIcons.search,
                                      style: AntdIconStyle(
                                        size: 18,
                                        color: Colors.brown,
                                      ),
                                    ),
                                  ),
                                  onChange: (v) => _onSearchChanged(v ?? ''),
                                  onClear: () {
                                    _searchController.clear();
                                    setState(() => _searchResults = []);
                                  },
                                  style: AntdInputStyle(
                                    textStyle: const TextStyle(fontSize: 12),
                                    bodyStyle: const AntdBoxStyle(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (_isSearching)
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: Colors.white,
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.all(8),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AntdLoading(size: 12, circular: true),
                                      SizedBox(width: 8),
                                      Text(
                                        'Mencari di Google Maps...',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_searchError != null)
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: Colors.white,
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.all(8),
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
                                AntdBox(
                                  style: AntdBoxStyle(
                                    color: Colors.white,
                                    margin: const EdgeInsets.only(top: 2),
                                    constraints: const BoxConstraints(
                                      maxHeight: 160,
                                    ),
                                    radius: BorderRadius.circular(8),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.15,
                                        ),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    padding: EdgeInsets.zero,
                                    itemCount: _searchResults.length,
                                    separatorBuilder: (_, _) =>
                                        const AntdDivider(),
                                    itemBuilder: (context, index) {
                                      final item = _searchResults[index];
                                      return AntdBox(
                                        style: const AntdBoxStyle(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                        ),
                                        onTap: () => _selectSearchResult(item),
                                        child: Row(
                                          children: [
                                            const AntdIcon(
                                              icon: AntdIcons.location,
                                              style: AntdIconStyle(
                                                size: 16,
                                                color: Colors.brown,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                item.formattedAddress,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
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
                      ],
                    ),
                  ),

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
                              hintText:
                                  'Contoh: Jl. Malioboro No. 10, Yogyakarta',
                              prefixIcon: const Icon(Icons.location_on_outlined),
                              errorText: _addressError,
                              suffixIcon: _isLoadingAddress
                                  ? const Padding(
                                      padding: EdgeInsets.all(12.0),
                                      child: AntdLoading(
                                        size: 16,
                                        circular: true,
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
                          AntdBox(
                            style: AntdBoxStyle(
                              color: Colors.blue.shade50.withAlpha(180),
                              radius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blue.shade200),
                              padding: const EdgeInsets.all(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.store_rounded,
                                      color: Colors.blue.shade800,
                                      size: 20,
                                    ),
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
                                    AntdTag(
                                      round: true,
                                      child: Text(
                                        'Opsional',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.blue.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Foto toko ditampilkan ke sales agar mudah dikenali saat kunjungan.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.blue.shade700,
                                  ),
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
                                        child: AntdBox(
                                          style: AntdBoxStyle(
                                            color: Colors.black54,
                                            size: 24,
                                            alignment: Alignment.center,
                                            radius: BorderRadius.circular(12),
                                          ),
                                          onTap: () => setState(
                                            () => _storeImageFile = null,
                                          ),
                                          child: const AntdIcon(
                                            icon: AntdIcons.close,
                                            style: AntdIconStyle(
                                              color: Colors.white,
                                              size: 16,
                                            ),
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
                                          errorBuilder: (ctx, obj, e) =>
                                              Container(
                                                height: 180,
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade200,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: const Center(
                                                  child: Icon(
                                                    Icons.broken_image_rounded,
                                                    size: 48,
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: AntdBox(
                                          style: AntdBoxStyle(
                                            color: Colors.black54,
                                            size: 24,
                                            alignment: Alignment.center,
                                            radius: BorderRadius.circular(12),
                                          ),
                                          onTap: () => setState(
                                            () => _existingPhotoUrl = null,
                                          ),
                                          child: const AntdIcon(
                                            icon: AntdIcons.close,
                                            style: AntdIconStyle(
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  AntdBox(
                                    style: AntdBoxStyle(
                                      height: 120,
                                      color: Colors.white,
                                      radius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.blue.shade300,
                                        width: 1.5,
                                        style: BorderStyle.solid,
                                      ),
                                    ),
                                    onTap: _showImageSourceSheet,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_a_photo_rounded,
                                          size: 36,
                                          color: Colors.blue.shade400,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Ketuk untuk tambah foto toko',
                                          style: TextStyle(
                                            color: Colors.blue.shade600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (_storeImageFile != null ||
                                    _existingPhotoUrl != null) ...[
                                  const SizedBox(height: 8),
                                  AntdButton(
                                    fill: AntdButtonFill.outline,
                                    color: AntdColor.primary,
                                    icon: const AntdIcon(
                                      child: Icon(Icons.edit_rounded, size: 16),
                                    ),
                                    onTap: _showImageSourceSheet,
                                    child: const Text('Ganti Foto'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // ── PENUGASAN SALES & PENJADWALAN KUNJUNGAN ─────────────
                          AntdBox(
                            style: AntdBoxStyle(
                              color: Colors.brown.shade50.withAlpha(150),
                              radius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.brown.shade200),
                              padding: const EdgeInsets.all(14),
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
                                // Pilih Sales Rep
                                _isLoadingSales
                                    ? const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(8.0),
                                          child: AntdLoading(
                                            size: 20,
                                            circular: true,
                                          ),
                                        ),
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Tugaskan ke Sales (Opsional)',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.brown.shade700,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          AntdBox(
                                            style: AntdBoxStyle(
                                              color: Colors.white,
                                              radius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: Colors.grey.shade400,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 12,
                                                  ),
                                            ),
                                            onTap: () {
                                              AntdActionSheet.show(
                                                [
                                                  AntdSheetAction(
                                                    title: const Text(
                                                      'Tidak ditugaskan (Bebas)',
                                                    ),
                                                    onTap: (_) => setState(
                                                      () =>
                                                          _selectedSalesId = null,
                                                    ),
                                                  ),
                                                  ..._salesUsers.map(
                                                    (u) => AntdSheetAction(
                                                      title: Text(
                                                        '${u['name']} (${u['email'] ?? "-"})',
                                                      ),
                                                      onTap: (_) => setState(
                                                        () => _selectedSalesId =
                                                            u['id'] as int?,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                cancelText: const Text('Batal'),
                                              );
                                            },
                                            child: Row(
                                              children: [
                                                const AntdIcon(
                                                  icon: AntdIcons.user,
                                                  style: AntdIconStyle(
                                                    color: Colors.brown,
                                                    size: 18,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _selectedSalesLabel(),
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ),
                                                const AntdIcon(
                                                  icon: AntdIcons.down,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),

                                // Jika Sales dipilih, tampilkan opsi penjadwalan & frekuensi daily
                                if (_selectedSalesId != null) ...[
                                  const SizedBox(height: 12),
                                  // Tanggal Kunjungan Awal
                                  AntdBox(
                                    style: AntdBoxStyle(
                                      color: Colors.white,
                                      radius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.grey.shade400,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                    ),
                                    onTap: _pickScheduledDate,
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
                                  const SizedBox(height: 10),
                                  // CHECKBOX FREKUENSI DAILY (HARIAN)
                                  AntdBox(
                                    style: AntdBoxStyle(
                                      color: Colors.white,
                                      radius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: _isDaily
                                            ? Colors.green.shade400
                                            : Colors.grey.shade300,
                                        width: _isDaily ? 1.5 : 1,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: AntdCheckbox(
                                      value: _isDaily,
                                      onChange: (val) => setState(
                                        () => _isDaily = val == true,
                                      ),
                                      extra: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              const Text(
                                                'Jadwal Kunjungan Harian (Daily)',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              AntdTag(
                                                color: AntdColor.success,
                                                fill: AntdTagFill.outline,
                                                round: true,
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
                                          const SizedBox(height: 4),
                                          const Text(
                                            'Cukup centang ini, toko otomatis dijadwalkan setiap hari untuk sales yang dipilih.',
                                            style: TextStyle(fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Save Button
                          AntdButton(
                            block: true,
                            color: AntdColor.primary,
                            loading: _isSaving,
                            icon: const AntdIcon(child: Icon(Icons.save)),
                            onTap: _isSaving ? null : _saveStore,
                            child: const Text(
                              'SIMPAN LOKASI TOKO',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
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
