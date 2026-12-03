import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../services/api_service.dart';
import '../common/inventory_history_screen.dart';

class SalesInventoryScreen extends StatefulWidget {
  const SalesInventoryScreen({super.key});

  @override
  State<SalesInventoryScreen> createState() => _SalesInventoryScreenState();
}

class _SalesInventoryScreenState extends State<SalesInventoryScreen> {
  final ApiService _apiService = ApiService();

  DateTime _date = DateTime.now();
  List<Product> _products = [];
  final Map<int, TextEditingController> _qtyControllers = {};
  final Map<int, ValueNotifier<int>> _quantityValues = {};
  final ValueNotifier<int> _totalCarried = ValueNotifier(0);
  final ValueNotifier<int> _overLimitCount = ValueNotifier(0);
  Map<String, dynamic>? _existingInventory;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      // Load products
      final rawProducts = await _apiService.getProducts();
      final products = rawProducts.map((e) => Product.fromJson(e)).toList();

      // Load existing inventory for today
      final dateStr = _dateString(_date);
      final inventoryData = await _apiService.getSalesInventory(date: dateStr);

      if (!mounted) return;

      // Setup controllers
      for (final c in _qtyControllers.values) {
        c.dispose();
      }
      for (final value in _quantityValues.values) {
        value.dispose();
      }
      _qtyControllers.clear();
      _quantityValues.clear();

      for (final p in products) {
        _qtyControllers[p.id] = TextEditingController(text: '0');
      }

      // Pre-fill from existing
      final existing = inventoryData['inventory'] as Map<String, dynamic>?;
      if (existing != null) {
        final items = existing['items'] as List<dynamic>? ?? [];
        for (final item in items) {
          final productId = item['product_id'] as int;
          final qty = item['quantity_carried'] as int? ?? 0;
          _qtyControllers[productId]?.text = qty.toString();
        }
        _notesController.text = (existing['notes'] as String?) ?? '';
      }

      var totalCarried = 0;
      var overLimitCount = 0;
      for (final product in products) {
        final controller = _qtyControllers[product.id]!;
        final initialQuantity = int.tryParse(controller.text) ?? 0;
        final quantityValue = ValueNotifier(initialQuantity);
        _quantityValues[product.id] = quantityValue;
        totalCarried += initialQuantity;
        if (initialQuantity > product.stock) overLimitCount++;

        controller.addListener(() {
          final quantity = int.tryParse(controller.text) ?? 0;
          final previousQuantity = quantityValue.value;
          if (quantity == previousQuantity) return;

          quantityValue.value = quantity;
          _totalCarried.value += quantity - previousQuantity;
          _overLimitCount.value +=
              (quantity > product.stock ? 1 : 0) -
              (previousQuantity > product.stock ? 1 : 0);
        });
      }
      _totalCarried.value = totalCarried;
      _overLimitCount.value = overLimitCount;

      setState(() {
        _products = products;
        _existingInventory = existing;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceAll('Exception: ', '');
      if (showLoading) {
        setState(() {
          _errorMessage = message;
          _isLoading = false;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Stok tersimpan, tetapi gagal memuat ulang: $message',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 7)),
      locale: const Locale('id', 'ID'),
      helpText: 'PILIH TANGGAL STOK BAWAAN',
      cancelText: 'BATAL',
      confirmText: 'PILIH',
    );
    if (picked != null && picked != _date) {
      setState(() {
        _date = picked;
      });
      _loadAll();
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    // ── Client-side stock validation ─────────────────────────────────────
    final overLimit = _products.where((p) {
      final qty = int.tryParse(_qtyControllers[p.id]?.text ?? '0') ?? 0;
      return qty > p.stock;
    }).toList();

    if (overLimit.isNotEmpty) {
      final names = overLimit
          .map((p) => '• ${p.name} (maks ${p.stock})')
          .join('\n');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Jumlah melebihi stok tersedia:\n$names'),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }
    // ────────────────────────────────────────────────────────────────────

    final items = _products
        .map(
          (p) => {
            'product_id': p.id,
            'quantity_carried':
                int.tryParse(_qtyControllers[p.id]?.text ?? '0') ?? 0,
          },
        )
        .where((item) => (item['quantity_carried'] as int) > 0)
        .toList();

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan minimal 1 produk yang dibawa'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final payload = {
        'date': _dateString(_date),
        'notes': _notesController.text.trim(),
        'items': items,
      };
      await _apiService.saveSalesInventory(payload);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Stok bawaan berhasil disimpan!'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadAll(showLoading: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted && _isSaving) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _dateString(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String get _dateLabel {
    final months = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${_date.day} ${months[_date.month]} ${_date.year}';
  }

  @override
  void dispose() {
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    for (final value in _quantityValues.values) {
      value.dispose();
    }
    _totalCarried.dispose();
    _overLimitCount.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Stok Bawaan Kanvas',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Riwayat Stok Bawaan',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const InventoryHistoryScreen(isAdmin: false),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildError()
          : Column(
              children: [
                // ── Header (Clean: Date Picker only) ───────────────────
                Container(
                  color: Colors.brown.shade800,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(25),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                color: Colors.amber,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Tanggal: $_dateLabel',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.edit_calendar_rounded,
                                color: Colors.white70,
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_existingInventory != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withAlpha(60),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.shade300,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: Colors.white,
                                size: 13,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Sudah diisi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // ── Form List ──────────────────────────────────────────
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    itemCount: _products.length + 2, // +2: info banner + notes
                    itemBuilder: (_, i) {
                      if (i == 0) return _buildInfoBanner();
                      if (i == _products.length + 1) return _buildNotesField();
                      return _buildProductRow(_products[i - 1]);
                    },
                  ),
                ),
              ],
            ),

      // ── Save Button ─────────────────────────────────────────────────────
      bottomNavigationBar: _isLoading || _errorMessage != null
          ? null
          : Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(15),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Bottom Indicators: Total Produk & Dibawa ──
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.brown.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _bottomStatItem('Total Produk', '${_products.length}'),
                        Container(width: 1, height: 26, color: Colors.brown.shade200),
                        ValueListenableBuilder<int>(
                          valueListenable: _totalCarried,
                          builder: (context, totalCarried, child) =>
                              _bottomStatItem('Total Dibawa', '$totalCarried Slop'),
                        ),
                        if (_existingInventory != null) ...[
                          Container(width: 1, height: 26, color: Colors.brown.shade200),
                          _bottomStatItem(
                            'Terjual',
                            '${_existingInventory!['total_sold'] ?? 0} Slop',
                          ),
                        ],
                      ],
                    ),
                  ),
                  _existingInventory != null
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.green.shade200),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.lock_rounded,
                                    color: Colors.green.shade800,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Stok Hari Ini Sudah Disimpan (Terkunci)',
                                      style: TextStyle(
                                        color: Colors.green.shade900,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Anda baru dapat mengisi stok bawaan kembali setelah berganti hari.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          child: ValueListenableBuilder<int>(
                            valueListenable: _overLimitCount,
                            builder: (context, overLimitCount, child) {
                              final hasOverLimit = overLimitCount > 0;
                              return ElevatedButton.icon(
                                onPressed: (_isSaving || hasOverLimit)
                                    ? null
                                    : _save,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: hasOverLimit
                                      ? Colors.red.shade200
                                      : Colors.brown.shade800,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        hasOverLimit
                                            ? Icons.warning_amber_rounded
                                            : Icons.save_rounded,
                                      ),
                                label: Text(
                                  _isSaving
                                      ? 'Menyimpan...'
                                      : hasOverLimit
                                      ? 'Ada stok yang melebihi batas!'
                                      : 'Simpan Stok Bawaan',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoBanner() {
    final isLocked = _existingInventory != null;
    if (isLocked) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: Colors.blue.shade800,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Stok barang bawaan untuk tanggal ini sudah disimpan dan tidak dapat diubah lagi. '
                'Stok bawaan hanya dapat diisi 1 kali per hari. Pengisian baru dapat dilakukan setelah berganti hari.',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.blue.shade900,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: Colors.amber.shade800,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Stok gudang admin akan berkurang otomatis saat Anda menyimpan stok bawaan. '
              'Pastikan jumlah yang dibawa sudah benar sebelum disimpan, karena stok bawaan hanya dapat diisi 1 kali per hari.',
              style: TextStyle(fontSize: 11, color: Colors.amber.shade900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 11),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _bottomStatItem(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.brown.shade700,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: Colors.brown.shade900,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildProductRow(Product p) {
    final controller = _qtyControllers[p.id]!;
    final quantityValue = _quantityValues[p.id]!;

    return ValueListenableBuilder<int>(
      valueListenable: quantityValue,
      builder: (context, currentQty, child) {
        final isOverLimit = currentQty > p.stock;
        final isAtLimit = currentQty >= p.stock;
        final stockColor = isOverLimit
            ? Colors.red.shade600
            : isAtLimit
            ? Colors.orange.shade700
            : Colors.green.shade700;

        // Get sold and remaining from existing inventory
        int? quantitySold;
        int? quantityRemaining;
        if (_existingInventory != null) {
          final items = _existingInventory!['items'] as List<dynamic>? ?? [];
          final existingItem = items.cast<Map<String, dynamic>>().firstWhere(
            (item) => item['product_id'] == p.id,
            orElse: () => {},
          );
          if (existingItem.isNotEmpty) {
            final sold = existingItem['quantity_sold'] as int? ?? 0;
            quantitySold = sold;
            final carried = existingItem['quantity_carried'] as int? ?? 0;
            quantityRemaining =
                existingItem['remaining'] as int? ?? (carried - sold);
          }
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isOverLimit ? Colors.red.shade300 : Colors.grey.shade200,
              width: isOverLimit ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(6),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isOverLimit
                            ? Colors.red.shade50
                            : Colors.brown.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.inventory_2_rounded,
                        color: isOverLimit
                            ? Colors.red.shade600
                            : Colors.brown.shade700,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'SKU: ${p.sku}  •  Rp ${_formatPrice(p.price)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: stockColor.withAlpha(20),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: stockColor.withAlpha(60),
                                  ),
                                ),
                                child: Text(
                                  isOverLimit
                                      ? '⚠ Stok gudang: ${p.stock}'
                                      : 'Stok gudang: ${p.stock}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: stockColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isOverLimit) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Melebihi stok! Maks yang bisa dibawa: ${p.stock}',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.red.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          // ── Show sold / remaining info if already saved today ─────
                          if (quantitySold != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade100),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.sell_rounded,
                                    size: 12,
                                    color: Colors.blue.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Terjual: $quantitySold',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.blue.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Icon(
                                    Icons.inventory_outlined,
                                    size: 12,
                                    color: Colors.green.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Sisa: $quantityRemaining',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Jumlah dibawa',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Row(
                      children: [
                        _stepBtn(
                          icon: Icons.remove_rounded,
                          enabled: _existingInventory == null && currentQty > 0,
                          color: Colors.brown,
                          onTap: () {
                            if (currentQty > 0) {
                              controller.text = (currentQty - 1).toString();
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 52,
                          child: TextField(
                            controller: controller,
                            readOnly: _existingInventory != null,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: isOverLimit
                                  ? Colors.red.shade700
                                  : _existingInventory != null
                                  ? Colors.grey.shade800
                                  : null,
                            ),
                            decoration: InputDecoration(
                              filled: _existingInventory != null,
                              fillColor: Colors.grey.shade100,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: isOverLimit
                                      ? Colors.red.shade400
                                      : Colors.grey.shade400,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: isOverLimit
                                      ? Colors.red.shade400
                                      : Colors.grey.shade400,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 4,
                              ),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _stepBtn(
                          icon: Icons.add_rounded,
                          enabled:
                              _existingInventory == null &&
                              currentQty < p.stock,
                          color: isAtLimit ? Colors.grey : Colors.brown,
                          onTap: () {
                            if (currentQty < p.stock) {
                              controller.text = (currentQty + 1).toString();
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                // ── Sold & remaining info (shown after inventory is saved) ────────
                if (_existingInventory != null)
                  Builder(
                    builder: (context) {
                      final items =
                          (_existingInventory!['items'] as List<dynamic>? ?? [])
                              .cast<Map<String, dynamic>>();
                      final existingItem = items.firstWhere(
                        (item) => item['product_id'] == p.id,
                        orElse: () => {},
                      );
                      if (existingItem.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final sold = existingItem['quantity_sold'] as int? ?? 0;
                      final remaining =
                          existingItem['remaining'] as int? ??
                          ((existingItem['quantity_carried'] as int? ?? 0) -
                              sold);
                      if (sold == 0 && remaining == 0) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.sell_rounded,
                                size: 13,
                                color: Colors.blue.shade700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Terjual: $sold',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.blue.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Icon(
                                Icons.inventory_outlined,
                                size: 13,
                                color: Colors.green.shade700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Sisa: $remaining bungkus',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: remaining == 0
                                      ? Colors.red.shade700
                                      : Colors.green.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stepBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool enabled = true,
    MaterialColor color = Colors.brown,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: enabled ? color.shade50 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? color.shade200 : Colors.grey.shade300,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? color.shade700 : Colors.grey.shade400,
        ),
      ),
    );
  }

  Widget _buildNotesField() {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catatan (opsional)',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _notesController,
            readOnly: _existingInventory != null,
            maxLines: 3,
            decoration: InputDecoration(
              filled: _existingInventory != null,
              fillColor: Colors.grey.shade50,
              hintText: 'Misal: stok ekspansi area baru, retur kemarin...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.all(10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Colors.red.shade400,
            size: 60,
          ),
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.red.shade600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _loadAll, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }

  String _formatPrice(double price) {
    final str = price.toStringAsFixed(0);
    final result = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if ((str.length - i) % 3 == 0 && i != 0) result.write('.');
      result.write(str[i]);
    }
    return result.toString();
  }
}
