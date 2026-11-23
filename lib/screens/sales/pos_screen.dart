import 'dart:async';
import 'package:flutter/material.dart';
import 'package:antd_flutter_mobile/index.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/antd_app_theme.dart';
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
  final _searchController = AntdInputController();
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
          AntdToast.show(
            '${product.name} (+1) ditambahkan ke keranjang!',
            position: AntdToastPosition.bottom,
            toast: const AntdToast(type: AntdToastType.success),
          );
        } else {
          AntdToast.show(
            'Stok ${product.name} telah mencapai batas (${product.stock}).',
            position: AntdToastPosition.bottom,
          );
        }
      } else {
        _searchController.text = scanned;
        if (!isSales) {
          productProvider.loadProducts(search: scanned, inStock: true);
        }
        AntdToast.show(
          'Produk dengan barcode "$scanned" tidak ditemukan dalam stok bawaan.',
          position: AntdToastPosition.bottom,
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

    final token = AntdTheme.ofToken(context);

    await AntdPopup(
      position: AntdPosition.bottom,
      style: AntdPopupStyle(
        bodyStyle: AntdBoxStyle(
          color: token.colorBgContainer,
          radius: 20.radius.top,
        ),
      ),
      builder: (close, _) {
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

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.75,
              child: Padding(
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
                        AntdIcon(
                          icon: AntdIcons.close,
                          onTap: () => close(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AntdInput(
                      placeholder: const Text('Cari nama toko / alamat...'),
                      prefix: const AntdIcon(icon: AntdIcons.search),
                      onChange: (val) {
                        setSheetState(() => filter = (val ?? '').trim());
                      },
                      style: AntdInputStyle(
                        bodyStyle: AntdBoxStyle(
                          color: token.colorBgLayout,
                          radius: 10.radius.all,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredStores.isEmpty
                          ? const Center(
                              child: AntdEmpty(
                                description: Text('Toko tidak ditemukan.'),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filteredStores.length,
                              separatorBuilder: (context, index) => const AntdDivider(),
                              itemBuilder: (context, index) {
                                final st = filteredStores[index];
                                final isSelected = posProvider.selectedStore?.id == st.id;
                                return AntdBox(
                                  style: const AntdBoxStyle(
                                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                                  ),
                                  onTap: () {
                                    posProvider.selectStore(st);
                                    close();
                                    AntdToast.show(
                                      'Toko "${st.name}" dipilih untuk transaksi ini.',
                                      position: AntdToastPosition.bottom,
                                      toast: const AntdToast(type: AntdToastType.success),
                                    );
                                  },
                                  child: Row(
                                    children: [
                                      AntdBox(
                                        style: AntdBoxStyle(
                                          color: isSelected ? Colors.green.shade100 : Colors.brown.shade50,
                                          radius: 20.radius.all,
                                          size: 40,
                                          alignment: Alignment.center,
                                        ),
                                        child: Icon(
                                          isSelected ? Icons.check_circle : Icons.store_mall_directory_rounded,
                                          color: isSelected ? Colors.green.shade800 : Colors.brown.shade800,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              st.name,
                                              style: TextStyle(
                                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                                color: isSelected ? Colors.green.shade900 : Colors.black87,
                                              ),
                                            ),
                                            Text(
                                              st.address,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected)
                                        const AntdTag(
                                          color: AntdColor.success,
                                          child: Text('Dipilih'),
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
            );
          },
        );
      },
    ).open();
  }

  Future<void> _checkoutAndPrintReceipt() async {
    final posProvider = Provider.of<PosProvider>(context, listen: false);

    if (posProvider.selectedStore == null) {
      AntdToast.show(
        'Silakan pilih toko pelanggan terlebih dahulu.',
        position: AntdToastPosition.bottom,
      );
      await _openStoreSelector();
      if (posProvider.selectedStore == null) return;
    }

    if (posProvider.cart.isEmpty) {
      AntdToast.show(
        'Keranjang belanja masih kosong.',
        position: AntdToastPosition.bottom,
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
      AntdToast.show(
        posProvider.errorMessage!,
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final posProvider = Provider.of<PosProvider>(context);
    final productProvider = Provider.of<ProductProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final isSales = authProvider.user?.isSales == true;

    final token = AntdTheme.ofToken(context);

    // For sales: use carried products; for admin: use full catalog
    final displayProducts = isSales
        ? posProvider.carriedProducts.where((p) {
            final q = _searchController.text.toLowerCase().trim();
            if (q.isEmpty) return true;
            return p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
          }).toList()
        : productProvider.products;

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Column(
        children: [
          AntdNavBar(
            safeArea: AntdPosition.top,
            onBack: () => Navigator.of(context).maybePop(),
            backIcon: const AntdIcon(icon: AntdIcons.left),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
            ),
          ),
          // Store Info Banner — tappable to change/select store
          AntdBox(
            onTap: _openStoreSelector,
            style: AntdBoxStyle(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: posProvider.selectedStore != null
                  ? Colors.green.shade50
                  : Colors.orange.shade50,
            ),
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

          // Search Bar with CameraX Scanner
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: AntdInput(
              controller: _searchController,
              placeholder: const Text('Cari produk / SKU / scan...'),
              prefix: const AntdIcon(icon: AntdIcons.search),
              suffix: AntdIcon(
                icon: AntdIcons.scanCode,
                style: const AntdIconStyle(color: Colors.brown),
                onTap: _scanBarcodeWithCamera,
              ),
              onChange: (v) => _onProductSearchChanged(v ?? ''),
              style: AntdInputStyle(
                bodyStyle: AntdBoxStyle(
                  color: token.colorBgContainer,
                  radius: 12.radius.all,
                  border: Border.all(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
          ),

          // Product Catalog Grid / List
          Expanded(
            child: posProvider.isLoading
                ? const Center(child: AntdLoading())
                : isSales && !posProvider.hasCarriedInventory
                    ? _buildNoInventoryBanner(context, posProvider)
                    : (isSales ? displayProducts.isEmpty : productProvider.products.isEmpty)
                        ? const Center(
                            child: AntdEmpty(
                              description: Text('Katalog produk kosong atau habis.'),
                            ),
                          )
                        : ListView.separated(
                            cacheExtent: 300,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            itemCount: displayProducts.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final product = displayProducts[index];
                              final qtyInCart = posProvider.cart[product] ?? 0;

                              return RepaintBoundary(
                                child: AntdBox(
                                  style: AntdBoxStyle(
                                    color: token.colorBgContainer,
                                    radius: 12.radius.all,
                                    padding: 12.all,
                                    border: Border.all(color: Colors.grey.shade200),
                                    shadows: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      AntdBox(
                                        style: AntdBoxStyle(
                                          color: Colors.amber.shade100,
                                          radius: 24.radius.all,
                                          size: 48,
                                          alignment: Alignment.center,
                                        ),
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
                                            AntdIcon(
                                              icon: AntdIcons.minusCircle,
                                              style: const AntdIconStyle(color: Colors.red),
                                              onTap: () => posProvider.updateCartQuantity(product, qtyInCart - 1),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                              child: Text(
                                                '$qtyInCart',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                              ),
                                            ),
                                            AntdIcon(
                                              icon: AntdIcons.addCircle,
                                              style: const AntdIconStyle(color: Colors.green),
                                              onTap: qtyInCart < product.stock
                                                  ? () => posProvider.updateCartQuantity(product, qtyInCart + 1)
                                                  : null,
                                            ),
                                          ],
                                        )
                                      else
                                        AntdButton(
                                          disabled: product.stock <= 0,
                                          onTap: product.stock > 0 ? () => posProvider.addToCart(product, 1) : null,
                                          child: const Text('Tambah'),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),

          // Bottom Cart Summary Bar
          if (posProvider.cart.isNotEmpty)
            AntdBox(
              style: AntdBoxStyle(
                color: token.colorBgContainer,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shadows: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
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
                    AntdButton(
                      color: posProvider.selectedStore != null ? AntdColor.primary : AntdColor.warning,
                      icon: const AntdIcon(icon: AntdIcons.receipt),
                      loading: posProvider.isLoading,
                      onTap: posProvider.isLoading ? null : _checkoutAndPrintReceipt,
                      child: Text(
                        posProvider.isLoading
                            ? 'Memproses...'
                            : 'Selesaikan & Cetak Struk',
                        style: const TextStyle(fontWeight: FontWeight.bold),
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

  Widget _buildNoInventoryBanner(BuildContext context, PosProvider posProvider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AntdBox(
              style: AntdBoxStyle(
                color: Colors.orange.shade50,
                radius: 16.radius.all,
                border: Border.all(color: Colors.orange.shade200),
                padding: const EdgeInsets.all(20),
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
                  AntdButton(
                    icon: const Icon(Icons.inventory_2_rounded),
                    onTap: () async {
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
                    child: const Text('Input Stok Bawaan Sekarang'),
                  ),
                  const SizedBox(height: 10),
                  AntdButton(
                    fill: AntdButtonFill.none,
                    icon: const AntdIcon(icon: AntdIcons.loop),
                    onTap: () => posProvider.loadCarriedInventory(),
                    child: const Text('Refresh'),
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
