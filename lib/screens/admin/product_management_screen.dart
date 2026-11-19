import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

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
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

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
    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const ['', '', '', '', '10'],
        builder: (ctx, controllers) => AlertDialog(
          title: const Text('Input Produk Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controllers[0],
                  decoration: const InputDecoration(
                    labelText: 'Nama Produk',
                    hintText: 'Contoh: Bacco Blend 50g',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controllers[1],
                  decoration: const InputDecoration(
                    labelText: 'SKU (Opsional)',
                    hintText: 'Otomatis jika kosong',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controllers[2],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Jual (Rp)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controllers[4],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Stok Awal',
                    hintText: '10',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controllers[3],
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi Produk',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = controllers[0].text.trim();
                final sku = controllers[1].text.trim();
                final price =
                    double.tryParse(controllers[2].text.trim()) ?? 0.0;
                final initialStock =
                    int.tryParse(controllers[4].text.trim()) ?? 0;
                final description = controllers[3].text.trim();

                if (name.isEmpty || price <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Nama dan harga produk wajib diisi.'),
                    ),
                  );
                  return;
                }

                Navigator.pop(ctx);
                final productProvider = Provider.of<ProductProvider>(
                  context,
                  listen: false,
                );
                final success = await productProvider.createProduct(
                  name: name,
                  sku: sku.isNotEmpty ? sku : null,
                  price: price,
                  initialStock: initialStock,
                  description: description.isNotEmpty ? description : null,
                );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Produk berhasil ditambahkan!'
                            : 'Gagal menambahkan produk.',
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.brown.shade800,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Barcode "$scannedCode" berhasil di-scan! Stok ${product.name} bertambah +1.'
                  : (provider.errorMessage ?? 'Gagal scan barcode.'),
            ),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showScanBarcodeModal(Product product) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const [''],
        builder: (ctx, controllers) => AlertDialog(
          title: Text('Input Barcode: ${product.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Setiap scan barcode yang berhasil akan menambah 1 stok secara otomatis.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 14),

              // CameraX Direct Scan Button
              ElevatedButton.icon(
                icon: const Icon(Icons.camera_alt),
                label: const Text('Buka Kamera Scan (CameraX)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _scanBarcodeWithCamera(product);
                },
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'ATAU KETIK',
                      style: TextStyle(fontSize: 11, color: Colors.black45),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 14),

              TextField(
                controller: controllers[0],
                decoration: InputDecoration(
                  labelText: 'Kode Barcode Manual',
                  hintText: 'Ketik kode barcode...',
                  prefixIcon: const Icon(Icons.qr_code_scanner),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.auto_awesome),
                    tooltip: 'Buat Kode Acak',
                    onPressed: () {
                      controllers[0].text =
                          'BC${DateTime.now().millisecondsSinceEpoch}';
                    },
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Input (+1 Stok)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.brown.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final barcode = controllers[0].text.trim();
                if (barcode.isEmpty) return;

                Navigator.pop(ctx);
                final provider = Provider.of<ProductProvider>(
                  context,
                  listen: false,
                );
                final success = await provider.scanBarcode(product.id, barcode);

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Barcode $barcode terinput. Stok bertambah +1!'
                            : (provider.errorMessage ?? 'Gagal scan barcode.'),
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAutoGenerateStockModal(Product product) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const ['5', 'BAC'],
        builder: (ctx, controllers) => AlertDialog(
          title: Text('Auto-Generate Stok: ${product.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sistem akan men-generate nomor barcode unik otomatis sesuai jumlah stok yang ditambahkan.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controllers[0],
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah Tambah Stok',
                  hintText: '5',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controllers[1],
                decoration: const InputDecoration(
                  labelText: 'Prefix Barcode (opsional)',
                  hintText: 'BAC',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.flash_on),
              label: const Text('Generate Stok'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.brown.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final qty = int.tryParse(controllers[0].text.trim()) ?? 0;
                final prefix = controllers[1].text.trim();
                if (qty <= 0) return;

                Navigator.pop(ctx);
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Berhasil generate $qty nomor barcode unik & stok bertambah!'
                            : 'Gagal generate barcode.',
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Produk & Stok'),
        backgroundColor: Colors.brown.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_edu_rounded),
            tooltip: 'Riwayat Stok Kanvas Sales',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const InventoryHistoryScreen(isAdmin: true),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_box),
            tooltip: 'Tambah Produk',
            onPressed: _showAddProductModal,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => productProvider.loadProducts(forceRefresh: true),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari produk, SKU, barcode...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: _onSearchChanged,
            ),
          ),

          // Product List
          Expanded(
            child: productProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () =>
                        productProvider.loadProducts(forceRefresh: true),
                    child: productProvider.products.isEmpty
                        ? const Center(child: Text('Belum ada produk.'))
                        : ListView.separated(
                            cacheExtent: 300,
                            padding: const EdgeInsets.all(12),
                            itemCount: productProvider.products.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final product = productProvider.products[index];

                              return RepaintBoundary(
                                child: Card(
                                  elevation: 2,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14.0),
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
                                                      fontWeight:
                                                          FontWeight.bold,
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
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                    color:
                                                        Colors.brown.shade900,
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: product.stock > 0
                                                        ? Colors.green.shade100
                                                        : Colors.red.shade100,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Stok: ${product.stock}',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 12,
                                                      color: product.stock > 0
                                                          ? Colors
                                                                .green
                                                                .shade900
                                                          : Colors.red.shade900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 20),

                                        // Actions for Stock Input (case.md requirements)
                                        Wrap(
                                          alignment: WrapAlignment.end,
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            IconButton.filledTonal(
                                              icon: const Icon(
                                                Icons.camera_alt,
                                                size: 18,
                                              ),
                                              tooltip: 'Scan Kamera Langsung (CameraX)',
                                              onPressed: () =>
                                                  _scanBarcodeWithCamera(
                                                    product,
                                                  ),
                                            ),
                                            OutlinedButton.icon(
                                              icon: const Icon(
                                                Icons.qr_code_scanner,
                                                size: 16,
                                              ),
                                              label: const Text('Scan (+1)'),
                                              onPressed: () =>
                                                  _showScanBarcodeModal(
                                                    product,
                                                  ),
                                            ),
                                            ElevatedButton.icon(
                                              icon: const Icon(
                                                Icons.auto_fix_high,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Auto-Gen Stok',
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.brown.shade800,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: () =>
                                                  _showAutoGenerateStockModal(
                                                    product,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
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
