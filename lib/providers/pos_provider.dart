import 'package:flutter/foundation.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/store.dart';
import '../services/api_service.dart';
import '../services/local_storage_service.dart';
import '../services/offline_sync_service.dart';

class PosProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  Store? _selectedStore;
  final Map<Product, int> _cart = {};
  double _cashPaid = 0.0;
  bool _isLoading = false;
  String? _errorMessage;

  // Canvas / carried inventory state
  bool _hasCarriedInventory = false;
  String? _noInventoryMessage;
  List<Product> _carriedProducts = [];

  Store? get selectedStore => _selectedStore;
  Map<Product, int> get cart => _cart;
  double get cashPaid => _cashPaid;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasCarriedInventory => _hasCarriedInventory;
  String? get noInventoryMessage => _noInventoryMessage;
  List<Product> get carriedProducts => _carriedProducts;

  /// Load today's canvas (carried) inventory products for POS.
  /// Returns false if no inventory has been taken today.
  Future<bool> loadCarriedInventory() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await _apiService.getSalesInventoryProducts();
      _hasCarriedInventory = data['has_inventory'] as bool? ?? false;

      if (!_hasCarriedInventory) {
        _noInventoryMessage = data['message'] as String? ??
            'Anda belum mengambil stok bawaan kanvas hari ini.';
        _carriedProducts = [];
      } else {
        _noInventoryMessage = null;
        final rawProducts = data['products'] as List<dynamic>? ?? [];
        _carriedProducts = rawProducts
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _hasCarriedInventory = false;
      _carriedProducts = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    return _hasCarriedInventory;
  }

  void selectStore(Store store) {
    _selectedStore = store;
    notifyListeners();
  }

  void clearSelectedStore() {
    _selectedStore = null;
    notifyListeners();
  }

  void addToCart(Product product, [int quantity = 1]) {
    final existingKey = _cart.keys.firstWhere(
      (p) => p.id == product.id,
      orElse: () => product,
    );

    final currentQty = _cart[existingKey] ?? 0;
    if (currentQty + quantity <= product.stock) {
      _cart[existingKey] = currentQty + quantity;
      notifyListeners();
    }
  }

  void updateCartQuantity(Product product, int quantity) {
    final existingKey = _cart.keys.firstWhere(
      (p) => p.id == product.id,
      orElse: () => product,
    );

    if (quantity <= 0) {
      _cart.remove(existingKey);
    } else if (quantity <= existingKey.stock) {
      _cart[existingKey] = quantity;
    }
    notifyListeners();
  }

  void removeFromCart(Product product) {
    _cart.removeWhere((p, _) => p.id == product.id);
    notifyListeners();
  }

  void clearCart({bool clearStore = false}) {
    _cart.clear();
    _cashPaid = 0.0;
    if (clearStore) {
      _selectedStore = null;
    }
    _errorMessage = null;
    notifyListeners();
  }

  void setCashPaid(double amount) {
    _cashPaid = amount;
    notifyListeners();
  }

  double get subtotal {
    double sum = 0.0;
    _cart.forEach((product, qty) {
      sum += product.price * qty;
    });
    return sum;
  }

  double get changeDue {
    if (_cashPaid < subtotal) {
      return 0.0;
    }
    return _cashPaid - subtotal;
  }

  bool get isPaymentValid => _selectedStore != null && _cart.isNotEmpty;

  Future<Map<String, dynamic>?> checkout() async {
    final selectedStore = _selectedStore;
    final total = subtotal;
    final cashPaid = _cashPaid > 0 ? _cashPaid : total;
    final itemsPayload = _cart.entries
        .map((entry) => {
              'product_id': entry.key.id,
              'quantity': entry.value,
            })
        .toList();

    if (selectedStore == null) {
      _errorMessage = 'Silakan pilih toko terlebih dahulu.';
      notifyListeners();
      return null;
    }

    if (itemsPayload.isEmpty) {
      _errorMessage = 'Keranjang belanja masih kosong.';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _apiService.createOrder({
        'store_id': selectedStore.id,
        'cash_paid': cashPaid,
        'payment_method': 'cash',
        'items': itemsPayload,
      });

      final order = Order.fromJson(res['order']);
      final receipt = res['receipt'];

      clearCart();
      _isLoading = false;
      notifyListeners();

      return {
        'order': order,
        'receipt': receipt,
      };
    } catch (e) {
      // Offline fallback: create offline order, deduct local carried stock, enqueue order
      try {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final clientUuid = 'order_${timestamp}_${selectedStore.id}';
        final invoiceNumber = 'INV-OFFLINE-$timestamp';
        final nowStr = DateTime.now().toIso8601String().replaceAll('T', ' ').substring(0, 19);

        final offlineOrderMap = {
          'client_uuid': clientUuid,
          'invoice_number': invoiceNumber,
          'store_id': selectedStore.id,
          'cash_paid': cashPaid,
          'payment_method': 'cash',
          'created_at': nowStr,
          'items': itemsPayload,
        };

        // 1. Enqueue offline order
        await LocalStorageService().enqueueOrder(offlineOrderMap);
        OfflineSyncService().markOffline();

        // 2. Deduct local carried inventory stock
        for (final entry in _cart.entries) {
          final product = entry.key;
          final qty = entry.value;
          final idx = _carriedProducts.indexWhere((p) => p.id == product.id);
          if (idx != -1) {
            final currentStock = _carriedProducts[idx].stock;
            final newStock = (currentStock - qty).clamp(0, 999999);
            _carriedProducts[idx] = _carriedProducts[idx].copyWith(stock: newStock);
          }
        }

        // 3. Build printable receipt payload
        final receipt = {
          'header': {
            'title': 'BACCO SALES (OFFLINE)',
            'invoice_number': invoiceNumber,
            'date': nowStr,
            'store_name': selectedStore.name,
            'store_address': selectedStore.address,
          },
          'items': _cart.entries
              .map((e) => {
                    'name': e.key.name,
                    'qty': e.value,
                    'price': e.key.price,
                    'subtotal': e.key.price * e.value,
                  })
              .toList(),
          'summary': {
            'total': total,
            'cash_paid': cashPaid,
            'change_due': changeDue,
          },
          'footer': 'Terima kasih (Transaksi Offline)',
        };

        // 4. Build offline Order model object
        final offlineOrder = Order(
          id: 0,
          userId: 0,
          invoiceNumber: invoiceNumber,
          storeId: selectedStore.id,
          storeName: selectedStore.name,
          totalAmount: total,
          cashPaid: cashPaid,
          changeDue: changeDue,
          paymentMethod: 'cash',
          createdAt: nowStr,
          items: _cart.entries
              .map((entry) => OrderItem(
                    id: 0,
                    productId: entry.key.id,
                    productName: entry.key.name,
                    quantity: entry.value,
                    unitPrice: entry.key.price,
                    subtotal: entry.key.price * entry.value,
                  ))
              .toList(),
        );

        clearCart();
        _isLoading = false;
        notifyListeners();

        return {
          'order': offlineOrder,
          'receipt': receipt,
        };
      } catch (offlineErr) {
        _errorMessage = offlineErr.toString().replaceAll('Exception: ', '');
        _isLoading = false;
        notifyListeners();
        return null;
      }
    }
  }
}
