import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';

import '../../config/antd_app_theme.dart';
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
  final Map<int, AntdInputController> _qtyControllers = {};
  final Map<int, ValueNotifier<int>> _quantityValues = {};
  final ValueNotifier<int> _totalCarried = ValueNotifier(0);
  final ValueNotifier<int> _overLimitCount = ValueNotifier(0);
  Map<String, dynamic>? _existingInventory;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  final _notesController = AntdInputController();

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
        _qtyControllers[p.id] = AntdInputController()..text = '0';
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
        AntdToast.show(
          'Stok tersimpan, tetapi gagal memuat ulang: $message',
          position: AntdToastPosition.bottom,
          toast: const AntdToast(type: AntdToastType.fail),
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
      AntdToast.show(
        'Jumlah melebihi stok tersedia:\n$names',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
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
      AntdToast.show(
        'Masukkan minimal 1 produk yang dibawa',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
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
      AntdToast.show(
        'Stok bawaan berhasil disimpan!',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.success),
      );
      await _loadAll(showLoading: false);
    } catch (e) {
      if (!mounted) return;
      AntdToast.show(
        e.toString().replaceAll('Exception: ', ''),
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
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

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const InventoryHistoryScreen(isAdmin: false),
      ),
    );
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
            title: const Text('Stok Bawaan Kanvas'),
            style: const AntdNavBarStyle(
              bodyStyle: AntdBoxStyle(color: BaccoColors.primary),
              titleStyle: AntdBoxStyle(
                textStyle: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backIconStyle: AntdIconStyle(color: Colors.white),
            ),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AntdIcon(
                  icon: AntdIcons.receipt,
                  onTap: _openHistory,
                  style: const AntdIconStyle(color: Colors.white, size: 20),
                ),
                const SizedBox(width: 16),
                AntdIcon(
                  icon: AntdIcons.loop,
                  onTap: _loadAll,
                  style: const AntdIconStyle(color: Colors.white, size: 20),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: AntdLoading(circular: true))
                : _errorMessage != null
                ? _buildError()
                : Column(
                    children: [
                      _buildHeader(),
                      // ── Form List ──────────────────────────────────
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          itemCount:
                              _products.length + 2, // +2: info banner + notes
                          itemBuilder: (_, i) {
                            if (i == 0) return _buildInfoBanner();
                            if (i == _products.length + 1) {
                              return _buildNotesField();
                            }
                            return _buildProductRow(_products[i - 1]);
                          },
                        ),
                      ),
                    ],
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
                color: token.colorBgContainer,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(15),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: _existingInventory != null
                  ? _buildLockedBanner()
                  : SizedBox(
                      width: double.infinity,
                      child: ValueListenableBuilder<int>(
                        valueListenable: _overLimitCount,
                        builder: (context, overLimitCount, child) {
                          final hasOverLimit = overLimitCount > 0;
                          return AntdButton(
                            block: true,
                            loading: _isSaving,
                            color: hasOverLimit
                                ? AntdColor.danger
                                : AntdColor.primary,
                            icon: hasOverLimit
                                ? const AntdIcon(
                                    icon: AntdIcons.exclamationCircle,
                                  )
                                : const AntdIcon(icon: AntdIcons.check),
                            onTap: (_isSaving || hasOverLimit) ? null : _save,
                            child: Text(
                              hasOverLimit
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
            ),
    );
  }

  Widget _buildHeader() {
    return AntdBox(
      style: const AntdBoxStyle(
        color: BaccoColors.primary,
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AntdBox(
            onTap: _pickDate,
            style: AntdBoxStyle(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: Colors.white.withAlpha(25),
              radius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AntdIcon(
                  icon: AntdIcons.calendar,
                  style: AntdIconStyle(color: Colors.amber, size: 16),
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
          const SizedBox(height: 10),
          Row(
            children: [
              _headerStat('Total Produk', '${_products.length}'),
              const SizedBox(width: 12),
              ValueListenableBuilder<int>(
                valueListenable: _totalCarried,
                builder: (context, totalCarried, child) =>
                    _headerStat('Dibawa', '$totalCarried Slop'),
              ),
              if (_existingInventory != null) ...[
                const SizedBox(width: 12),
                _headerStat(
                  'Terjual',
                  '${_existingInventory!['total_sold'] ?? 0} Slop',
                ),
              ],
              const Spacer(),
              if (_existingInventory != null)
                AntdBox(
                  style: AntdBoxStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    color: Colors.green.withAlpha(60),
                    radius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AntdIcon(
                        icon: AntdIcons.checkCircle,
                        style: AntdIconStyle(color: Colors.white, size: 13),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Sudah diisi',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLockedBanner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AntdBox(
          style: AntdBoxStyle(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            color: Colors.green.shade50,
            radius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AntdIcon(
                icon: AntdIcons.lock,
                style: AntdIconStyle(color: Colors.green, size: 18),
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
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildInfoBanner() {
    final isLocked = _existingInventory != null;
    if (isLocked) {
      return AntdBox(
        style: AntdBoxStyle(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          color: Colors.blue.shade50,
          radius: BorderRadius.circular(10),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AntdIcon(
              icon: AntdIcons.lock,
              style: AntdIconStyle(size: 18, color: Colors.blue),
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

    return AntdBox(
      style: AntdBoxStyle(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        color: Colors.amber.shade50,
        radius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AntdIcon(
            icon: AntdIcons.exclamationCircle,
            style: AntdIconStyle(size: 16, color: Colors.amber),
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

        return AntdBox(
          style: AntdBoxStyle(
            margin: const EdgeInsets.only(bottom: 8),
            color: Colors.white,
            radius: BorderRadius.circular(12),
            border: Border.all(
              color: isOverLimit ? Colors.red.shade300 : Colors.grey.shade200,
              width: isOverLimit ? 1.5 : 1,
            ),
            shadows: [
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
                    AntdBox(
                      style: AntdBoxStyle(
                        size: 42,
                        alignment: Alignment.center,
                        color: isOverLimit
                            ? Colors.red.shade50
                            : Colors.brown.shade50,
                        radius: BorderRadius.circular(10),
                      ),
                      child: AntdIcon(
                        icon: AntdIcons.appstore,
                        style: AntdIconStyle(
                          size: 22,
                          color: isOverLimit
                              ? Colors.red.shade600
                              : Colors.brown.shade700,
                        ),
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
                              AntdBox(
                                style: AntdBoxStyle(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  color: stockColor.withAlpha(20),
                                  radius: BorderRadius.circular(8),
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
                          // ── Show sold / remaining info if already saved today ──
                          if (quantitySold != null) ...[
                            const SizedBox(height: 6),
                            AntdBox(
                              style: AntdBoxStyle(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                color: Colors.blue.shade50,
                                radius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade100),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AntdIcon(
                                    icon: AntdIcons.shopbag,
                                    style: AntdIconStyle(
                                      size: 12,
                                      color: Colors.blue,
                                    ),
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
                                  const AntdIcon(
                                    icon: AntdIcons.histogram,
                                    style: AntdIconStyle(
                                      size: 12,
                                      color: Colors.green,
                                    ),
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
                          width: 56,
                          child: AntdInput(
                            controller: controller,
                            readOnly: _existingInventory != null,
                            clearable: false,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            style: AntdInputStyle(
                              textStyle: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: isOverLimit
                                    ? Colors.red.shade700
                                    : _existingInventory != null
                                    ? Colors.grey.shade800
                                    : null,
                              ),
                              bodyStyle: AntdBoxStyle(
                                color: _existingInventory != null
                                    ? Colors.grey.shade100
                                    : Colors.white,
                                radius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isOverLimit
                                      ? Colors.red.shade400
                                      : Colors.grey.shade400,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 8,
                                ),
                              ),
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
                // ── Sold & remaining info (shown after inventory is saved) ──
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
                        child: AntdBox(
                          style: AntdBoxStyle(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            color: Colors.blue.shade50,
                            radius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.shade100),
                          ),
                          child: Row(
                            children: [
                              const AntdIcon(
                                icon: AntdIcons.shopbag,
                                style: AntdIconStyle(
                                  size: 13,
                                  color: Colors.blue,
                                ),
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
                              const AntdIcon(
                                icon: AntdIcons.histogram,
                                style: AntdIconStyle(
                                  size: 13,
                                  color: Colors.green,
                                ),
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
    return AntdBox(
      onTap: enabled ? onTap : null,
      style: AntdBoxStyle(
        size: 32,
        alignment: Alignment.center,
        color: enabled ? color.shade50 : Colors.grey.shade100,
        radius: BorderRadius.circular(8),
        border: Border.all(
          color: enabled ? color.shade200 : Colors.grey.shade300,
        ),
      ),
      child: AntdIcon(
        child: Icon(
          icon,
          size: 18,
          color: enabled ? color.shade700 : Colors.grey.shade400,
        ),
      ),
    );
  }

  Widget _buildNotesField() {
    return AntdBox(
      style: AntdBoxStyle(
        margin: const EdgeInsets.only(top: 8, bottom: 12),
        padding: const EdgeInsets.all(14),
        color: Colors.white,
        radius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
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
          AntdTextArea(
            controller: _notesController,
            readOnly: _existingInventory != null,
            maxLines: 3,
            showCount: false,
            placeholder: const Text(
              'Misal: stok ekspansi area baru, retur kemarin...',
            ),
            style: AntdInputStyle(
              bodyStyle: AntdBoxStyle(
                color: _existingInventory != null
                    ? Colors.grey.shade50
                    : Colors.white,
                radius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
                padding: const EdgeInsets.all(10),
              ),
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
          AntdIcon(
            icon: AntdIcons.exclamationCircle,
            style: AntdIconStyle(size: 60, color: Colors.red.shade400),
          ),
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.red.shade600),
          ),
          const SizedBox(height: 16),
          AntdButton(onTap: _loadAll, child: const Text('Coba Lagi')),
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
