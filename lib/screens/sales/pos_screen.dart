import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/store.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pos_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/store_provider.dart';
import '../common/barcode_scanner_screen.dart';
import 'receipt_screen.dart';
import 'sales_inventory_screen.dart';

class PosScreen extends StatefulWidget {
  final Store? store;
  const PosScreen({super.key, this.store});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.store != null) {
        Provider.of<PosProvider>(context, listen: false).selectStore(widget.store!);
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final posProvider = Provider.of<PosProvider>(context, listen: false);

      if (authProvider.user?.isSales == true) {
        // Sales: load carried inventory products for today
        posProvider.loadCarriedInventory();
      } else {
        // Admin: load all products from master catalog
        Provider.of<ProductProvider>(context, listen: false).loadProducts(inStock: true);
      }

      Provider.of<StoreProvider>(context, listen: false).loadStores();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onProductSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.user?.isSales == true) {
        // For sales, search is local within carried products
        setState(() {}); // trigger rebuild with filter
      } else {
        Provider.of<ProductProvider>(
          context,
          listen: false,
        ).loadProducts(search: query.trim(), inStock: true);
      }
    });
  }

  Future<void> _scanBarcodeWithCamera() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(
          title: 'Scan Produk Penjualan',
          subtitle: 'Arahkan kamera ke barcode rokok untuk menambah ke keranjang',
        ),
      ),
    );

    if (scanned != null && scanned.isNotEmpty && mounted) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final posProvider = Provider.of<PosProvider>(context, listen: false);
      final productProvider = Provider.of<ProductProvider>(context, listen: false);

      final isSales = authProvider.user?.isSales == true;
      final productList = isSales ? posProvider.carriedProducts : productProvider.products;

      final matches = productList.where((p) =>
        p.sku.toLowerCase() == scanned.toLowerCase() ||
        p.name.toLowerCase().contains(scanned.toLowerCase())
      ).toList();

      if (matches.isNotEmpty) {
        final product = matches.first;
        final currentQty = posProvider.cart[product] ?? 0;
        if (currentQty < product.stock) {
          posProvider.addToCart(product, 1);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${product.name} (+1) ditambahkan ke keranjang!'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Stok ${product.name} telah mencapai batas (${product.stock}).'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        _searchController.text = scanned;
        if (!isSales) {
          productProvider.loadProducts(search: scanned, inStock: true);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Produk dengan barcode "$scanned" tidak ditemukan dalam stok bawaan.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _openStoreSelector() async {
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final posProvider = Provider.of<PosProvider>(context, listen: false);

    if (storeProvider.stores.isEmpty) {
      await storeProvider.loadStores();
    }

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String filter = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final filteredStores = storeProvider.stores.where((s) {
              if (filter.isEmpty) return true;
              final q = filter.toLowerCase();
              return s.name.toLowerCase().contains(q) ||
                  s.address.toLowerCase().contains(q) ||
                  (s.ownerName != null && s.ownerName!.toLowerCase().contains(q));
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pilih Toko Pelanggan',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari nama toko / alamat...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setSheetState(() => filter = val.trim());
                    },
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filteredStores.isEmpty
                        ? const Center(child: Text('Toko tidak ditemukan.'))
                        : ListView.separated(
                            itemCount: filteredStores.length,
                            separatorBuilder: (context, index) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final st = filteredStores[index];
                              final isSelected = posProvider.selectedStore?.id == st.id;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isSelected ? Colors.green.shade100 : Colors.brown.shade50,
                                  child: Icon(
                                    isSelected ? Icons.check_circle : Icons.store_mall_directory_rounded,
                                    color: isSelected ? Colors.green.shade800 : Colors.brown.shade800,
                                  ),
                                ),
                                title: Text(
                                  st.name,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    color: isSelected ? Colors.green.shade900 : Colors.black87,
                                  ),
                                ),
                                subtitle: Text(
                                  st.address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: isSelected
                                    ? const Chip(
                                        label: Text('Dipilih', style: TextStyle(fontSize: 11, color: Colors.white)),
                                        backgroundColor: Colors.green,
                                      )
                                    : null,
                                onTap: () {
                                  posProvider.selectStore(st);
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Toko "${st.name}" dipilih untuk transaksi ini.'),
                                      duration: const Duration(seconds: 2),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _checkoutAndPrintReceipt() async {
    final posProvider = Provider.of<PosProvider>(context, listen: false);

    if (posProvider.selectedStore == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih toko pelanggan terlebih dahulu.'),
          backgroundColor: Colors.orange,
        ),
      );
      await _openStoreSelector();
      if (posProvider.selectedStore == null) return;
    }

    if (posProvider.cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keranjang belanja masih kosong.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final result = await posProvider.checkout();
    if (result != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReceiptScreen(
            order: result['order'],
            receiptData: result['receipt'],
          ),
        ),
      );
    } else if (mounted && posProvider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(posProvider.errorMessage!),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final posProvider = Provider.of<PosProvider>(context);
    final productProvider = Provider.of<ProductProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final isSales = authProvider.user?.isSales == true;

    // For sales: use carried products; for admin: use full catalog
    final displayProducts = isSales
        ? posProvider.carriedProducts.where((p) {
            final q = _searchController.text.toLowerCase().trim();
            if (q.isEmpty) return true;
            return p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
          }).toList()
        : productProvider.products;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Penjualan Bacco ke Toko', style: TextStyle(fontSize: 16)),
            if (posProvider.selectedStore != null)
              Text(
                posProvider.selectedStore!.name,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        backgroundColor: Colors.brown.shade800,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Store Info Banner — tappable to change/select store
          InkWell(
            onTap: _openStoreSelector,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: posProvider.selectedStore != null
                  ? Colors.green.shade50
                  : Colors.orange.shade50,
              child: Row(
                children: [
                  Icon(
                    posProvider.selectedStore != null
                        ? Icons.check_circle
                        : Icons.store_mall_directory_rounded,
                    color: posProvider.selectedStore != null
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          posProvider.selectedStore != null
                              ? 'Toko Pelanggan (Check-In ✅)'
                              : 'Ketuk untuk memilih toko pelanggan',
                          style: TextStyle(
                            fontSize: 11,
                            color: posProvider.selectedStore != null
                                ? Colors.green.shade800
                                : Colors.orange.shade800,
                          ),
                        ),
                        Text(
                          posProvider.selectedStore?.name ??
                              'Belum ada toko dipilih — Ketuk di sini',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: posProvider.selectedStore != null
                                ? Colors.green.shade900
                                : Colors.orange.shade900,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (posProvider.selectedStore?.address != null)
                          Text(
                            posProvider.selectedStore!.address,
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.edit_note_rounded,
                    color: posProvider.selectedStore != null
                        ? Colors.green.shade600
                        : Colors.orange.shade600,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          // Search Bar with CameraX Scanner
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari produk / SKU / scan...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner, color: Colors.brown),
                  tooltip: 'Scan Barcode Kamera (CameraX)',
                  onPressed: _scanBarcodeWithCamera,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: _onProductSearchChanged,
            ),
          ),

          // Product Catalog Grid / List
          Expanded(
            child: posProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : isSales && !posProvider.hasCarriedInventory
                    ? _buildNoInventoryBanner(context, posProvider)
                    : (isSales ? displayProducts.isEmpty : productProvider.products.isEmpty)
                        ? const Center(child: Text('Katalog produk kosong atau habis.'))
                        : ListView.separated(
                            cacheExtent: 300,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            itemCount: displayProducts.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final product = displayProducts[index];
                              final qtyInCart = posProvider.cart[product] ?? 0;

                              return RepaintBoundary(
                                child: Card(
                                  elevation: 1,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12.0),
                                    child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor: Colors.amber.shade100,
                                        child: Icon(Icons.smoking_rooms, color: Colors.brown.shade800),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              product.name,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                            ),
                                            Text(
                                              isSales
                                                  ? 'Sisa bawaan: ${product.stock} bungkus'
                                                  : 'SKU: ${product.sku} • Stok: ${product.stock}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: product.stock <= 5 ? Colors.red : Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              currencyFormatter.format(product.price),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.brown.shade800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (qtyInCart > 0)
                                        Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                                              onPressed: () => posProvider.updateCartQuantity(product, qtyInCart - 1),
                                            ),
                                            Text(
                                              '$qtyInCart',
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                              onPressed: qtyInCart < product.stock
                                                  ? () => posProvider.updateCartQuantity(product, qtyInCart + 1)
                                                  : null,
                                            ),
                                          ],
                                        )
                                      else
                                        ElevatedButton(
                                          onPressed: product.stock > 0 ? () => posProvider.addToCart(product, 1) : null,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.brown.shade700,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          child: const Text('Tambah'),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
          ),

          // Bottom Cart Summary Bar
          if (posProvider.cart.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, -2)),
                ],
              ),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${posProvider.cart.length} Jenis Item',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        Text(
                          currencyFormatter.format(posProvider.subtotal),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade900,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      icon: posProvider.isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.receipt_long_rounded),
                      label: Text(
                        posProvider.isLoading
                            ? 'Memproses...'
                            : 'Selesaikan & Cetak Struk',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: posProvider.selectedStore != null
                            ? Colors.brown.shade800
                            : Colors.orange.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: posProvider.isLoading ? null : _checkoutAndPrintReceipt,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNoInventoryBanner(BuildContext context, PosProvider posProvider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 64, color: Colors.orange.shade700),
                  const SizedBox(height: 16),
                  Text(
                    'Stok Bawaan Belum Diisi',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade900,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    posProvider.noInventoryMessage ??
                        'Anda belum mengambil stok bawaan kanvas hari ini. '
                        'Silakan input stok bawaan terlebih dahulu sebelum berjualan.',
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.inventory_2_rounded),
                    label: const Text('Input Stok Bawaan Sekarang'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown.shade800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SalesInventoryScreen(),
                        ),
                      );
                      // After returning, reload carried inventory
                      if (context.mounted) {
                        posProvider.loadCarriedInventory();
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                    onPressed: () => posProvider.loadCarriedInventory(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
