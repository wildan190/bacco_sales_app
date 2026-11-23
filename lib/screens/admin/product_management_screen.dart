import 'dart:async';

import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
import '../../models/product.dart';
import '../../providers/product_provider.dart';
import '../../widgets/text_editing_controller_scope.dart';
import '../common/barcode_scanner_screen.dart';
import '../common/inventory_history_screen.dart';

class ProductManagementScreen extends StatefulWidget {
  const ProductManagementScreen({super.key});

  @override
  State<ProductManagementScreen> createState() =>
      _ProductManagementScreenState();
}

class _ProductManagementScreenState extends State<ProductManagementScreen> {
  final currencyFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final _searchController = AntdInputController();
  Timer? _searchDebounce;

  AntdInputStyle get _dialogInputStyle => AntdInputStyle(
    bodyStyle: AntdBoxStyle(
      radius: BorderRadius.circular(8),
      border: Border.all(color: Colors.grey.shade300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ProductProvider>(context, listen: false).loadProducts();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      Provider.of<ProductProvider>(
        context,
        listen: false,
      ).loadProducts(search: query.trim());
    });
  }

  Future<void> _showAddProductModal() async {
    await AntdDialog(
      title: const Text('Input Produk Baru'),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const ['', '', '', '', '10'],
        builder: (ctx, controllers) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nama Produk',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[0].text,
              placeholder: const Text('Contoh: Bacco Blend 50g'),
              onChange: (v) => controllers[0].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 10),
            const Text(
              'SKU (Opsional)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[1].text,
              placeholder: const Text('Otomatis jika kosong'),
              onChange: (v) => controllers[1].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 10),
            const Text(
              'Harga Jual (Rp)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[2].text,
              keyboardType: TextInputType.number,
              prefix: const Text('Rp '),
              onChange: (v) => controllers[2].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 10),
            const Text(
              'Stok Awal',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[4].text,
              keyboardType: TextInputType.number,
              placeholder: const Text('10'),
              onChange: (v) => controllers[4].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 10),
            const Text(
              'Deskripsi Produk',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[3].text,
              onChange: (v) => controllers[3].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AntdButton(
                    fill: AntdButtonFill.none,
                    onTap: () => close(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AntdButton(
                    color: AntdColor.primary,
                    onTap: () async {
                      final name = controllers[0].text.trim();
                      final sku = controllers[1].text.trim();
                      final price =
                          double.tryParse(controllers[2].text.trim()) ?? 0.0;
                      final initialStock =
                          int.tryParse(controllers[4].text.trim()) ?? 0;
                      final description = controllers[3].text.trim();

                      if (name.isEmpty || price <= 0) {
                        AntdToast.show('Nama dan harga produk wajib diisi.');
                        return;
                      }

                      close();
                      final productProvider = Provider.of<ProductProvider>(
                        context,
                        listen: false,
                      );
                      final success = await productProvider.createProduct(
                        name: name,
                        sku: sku.isNotEmpty ? sku : null,
                        price: price,
                        initialStock: initialStock,
                        description: description.isNotEmpty
                            ? description
                            : null,
                      );

                      if (mounted) {
                        AntdToast.show(
                          success
                              ? 'Produk berhasil ditambahkan!'
                              : 'Gagal menambahkan produk.',
                          position: AntdToastPosition.bottom,
                          toast: AntdToast(
                            type: success
                                ? AntdToastType.success
                                : AntdToastType.fail,
                          ),
                        );
                      }
                    },
                    child: const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).open<void>();
  }

  Future<void> _scanBarcodeWithCamera(Product product) async {
    final scannedCode = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => BarcodeScannerScreen(
          title: 'Scan: ${product.name}',
          subtitle: 'Arahkan kamera ke barcode fisik untuk input +1 stok',
        ),
      ),
    );

    if (scannedCode != null && scannedCode.isNotEmpty && mounted) {
      final provider = Provider.of<ProductProvider>(context, listen: false);
      final success = await provider.scanBarcode(product.id, scannedCode);

      if (mounted) {
        AntdToast.show(
          success
              ? 'Barcode "$scannedCode" berhasil di-scan! Stok ${product.name} bertambah +1.'
              : (provider.errorMessage ?? 'Gagal scan barcode.'),
          position: AntdToastPosition.bottom,
          toast: AntdToast(
            type: success ? AntdToastType.success : AntdToastType.fail,
          ),
        );
      }
    }
  }

  Future<void> _showScanBarcodeModal(Product product) async {
    await AntdDialog(
      title: Text('Input Barcode: ${product.name}'),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const [''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Setiap scan barcode yang berhasil akan menambah 1 stok secara otomatis.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 14),

              // CameraX Direct Scan Button
              AntdButton(
                block: true,
                color: AntdColor.primary,
                icon: const AntdIcon(child: Icon(Icons.camera_alt)),
                onTap: () async {
                  close();
                  await _scanBarcodeWithCamera(product);
                },
                child: const Text('Buka Kamera Scan (CameraX)'),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: AntdDivider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'ATAU KETIK',
                      style: TextStyle(fontSize: 11, color: Colors.black45),
                    ),
                  ),
                  Expanded(child: AntdDivider()),
                ],
              ),
              const SizedBox(height: 14),
              AntdInput(
                value: controllers[0].text,
                placeholder: const Text('Ketik kode barcode...'),
                prefix: const AntdIcon(child: Icon(Icons.qr_code_scanner)),
                suffix: AntdIcon(
                  onTap: () {
                    setModalState(() {
                      controllers[0].text =
                          'BC${DateTime.now().millisecondsSinceEpoch}';
                    });
                  },
                  child: const Icon(Icons.auto_awesome),
                ),
                onChange: (v) => controllers[0].text = v ?? '',
                style: _dialogInputStyle,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: AntdButton(
                      fill: AntdButtonFill.none,
                      onTap: () => close(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AntdButton(
                      color: AntdColor.primary,
                      icon: const AntdIcon(icon: AntdIcons.check),
                      onTap: () async {
                        final barcode = controllers[0].text.trim();
                        if (barcode.isEmpty) return;

                        close();
                        final provider = Provider.of<ProductProvider>(
                          context,
                          listen: false,
                        );
                        final success = await provider.scanBarcode(
                          product.id,
                          barcode,
                        );

                        if (mounted) {
                          AntdToast.show(
                            success
                                ? 'Barcode $barcode terinput. Stok bertambah +1!'
                                : (provider.errorMessage ??
                                      'Gagal scan barcode.'),
                            position: AntdToastPosition.bottom,
                            toast: AntdToast(
                              type: success
                                  ? AntdToastType.success
                                  : AntdToastType.fail,
                            ),
                          );
                        }
                      },
                      child: const Text('Input (+1 Stok)'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).open<void>();
  }

  Future<void> _showAutoGenerateStockModal(Product product) async {
    await AntdDialog(
      title: Text('Auto-Generate Stok: ${product.name}'),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const ['5', 'BAC'],
        builder: (ctx, controllers) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sistem akan men-generate nomor barcode unik otomatis sesuai jumlah stok yang ditambahkan.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            const Text(
              'Jumlah Tambah Stok',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[0].text,
              keyboardType: TextInputType.number,
              placeholder: const Text('5'),
              onChange: (v) => controllers[0].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 10),
            const Text(
              'Prefix Barcode (opsional)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AntdInput(
              value: controllers[1].text,
              placeholder: const Text('BAC'),
              onChange: (v) => controllers[1].text = v ?? '',
              style: _dialogInputStyle,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AntdButton(
                    fill: AntdButtonFill.none,
                    onTap: () => close(),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AntdButton(
                    color: AntdColor.primary,
                    icon: const AntdIcon(child: Icon(Icons.flash_on)),
                    onTap: () async {
                      final qty = int.tryParse(controllers[0].text.trim()) ?? 0;
                      final prefix = controllers[1].text.trim();
                      if (qty <= 0) return;

                      close();
                      final provider = Provider.of<ProductProvider>(
                        context,
                        listen: false,
                      );
                      final success = await provider.generateStock(
                        product.id,
                        qty,
                        prefix: prefix.isNotEmpty ? prefix : null,
                      );

                      if (mounted) {
                        AntdToast.show(
                          success
                              ? 'Berhasil generate $qty nomor barcode unik & stok bertambah!'
                              : 'Gagal generate barcode.',
                          position: AntdToastPosition.bottom,
                          toast: AntdToast(
                            type: success
                                ? AntdToastType.success
                                : AntdToastType.fail,
                          ),
                        );
                      }
                    },
                    child: const Text('Generate Stok'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).open<void>();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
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
            title: const Text('Kelola Produk & Stok'),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AntdIcon(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const InventoryHistoryScreen(isAdmin: true),
                      ),
                    );
                  },
                  child: const Icon(
                    Icons.history_edu_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                AntdIcon(
                  onTap: _showAddProductModal,
                  child: const Icon(Icons.add_box, color: Colors.white),
                ),
                const SizedBox(width: 10),
                AntdIcon(
                  icon: AntdIcons.loop,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => productProvider.loadProducts(forceRefresh: true),
                ),
              ],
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

          // Search Bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: AntdInput(
              controller: _searchController,
              placeholder: const Text('Cari produk, SKU, barcode...'),
              prefix: const AntdIcon(icon: AntdIcons.search),
              clearable: true,
              onChange: (v) => _onSearchChanged(v ?? ''),
              onSubmitted: _onSearchChanged,
              style: AntdInputStyle(
                bodyStyle: AntdBoxStyle(
                  color: token.colorBgContainer,
                  radius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                ),
              ),
            ),
          ),

          // Product List
          Expanded(
            child: productProvider.isLoading
                ? const Center(child: AntdLoading())
                : RefreshIndicator(
                    onRefresh: () =>
                        productProvider.loadProducts(forceRefresh: true),
                    child: productProvider.products.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.15,
                              ),
                              const AntdEmpty(
                                description: Text('Belum ada produk.'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            cacheExtent: 300,
                            padding: const EdgeInsets.all(12),
                            itemCount: productProvider.products.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final product = productProvider.products[index];

                              return RepaintBoundary(
                                child: AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                    padding: const EdgeInsets.all(14.0),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.05,
                                        ),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  product.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                                Text(
                                                  'SKU: ${product.sku}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.black54,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                currencyFormatter.format(
                                                  product.price,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                  color:
                                                      BaccoColors.primaryDark,
                                                ),
                                              ),
                                              AntdBox(
                                                style: AntdBoxStyle(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  color: product.stock > 0
                                                      ? Colors.green.shade100
                                                      : Colors.red.shade100,
                                                  radius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'Stok: ${product.stock}',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: product.stock > 0
                                                        ? Colors.green.shade900
                                                        : Colors.red.shade900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: AntdDivider(),
                                      ),

                                      // Actions for Stock Input (case.md requirements)
                                      Wrap(
                                        alignment: WrapAlignment.end,
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          AntdButton(
                                            fill: AntdButtonFill.none,
                                            color: AntdColor.primary,
                                            size: AntdSize.small,
                                            icon: const AntdIcon(
                                              child: Icon(
                                                Icons.camera_alt,
                                                size: 18,
                                              ),
                                            ),
                                            onTap: () =>
                                                _scanBarcodeWithCamera(product),
                                          ),
                                          AntdButton(
                                            fill: AntdButtonFill.outline,
                                            size: AntdSize.small,
                                            icon: const AntdIcon(
                                              child: Icon(
                                                Icons.qr_code_scanner,
                                                size: 16,
                                              ),
                                            ),
                                            onTap: () =>
                                                _showScanBarcodeModal(product),
                                            child: const Text('Scan (+1)'),
                                          ),
                                          AntdButton(
                                            fill: AntdButtonFill.solid,
                                            color: AntdColor.primary,
                                            size: AntdSize.small,
                                            icon: const AntdIcon(
                                              child: Icon(
                                                Icons.auto_fix_high,
                                                size: 16,
                                              ),
                                            ),
                                            onTap: () =>
                                                _showAutoGenerateStockModal(
                                                  product,
                                                ),
                                            child: const Text('Auto-Gen Stok'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
