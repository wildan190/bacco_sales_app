import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  User? _user;
  bool _isLoading = false;
  bool _isCheckingAuth = false;
  String? _errorMessage;

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// True hanya saat pengecekan sesi awal (bukan saat proses login).
  /// Dipakai AuthGate agar layar login tidak tertutup oleh layar loading.
  bool get isCheckingAuth => _isCheckingAuth;
  bool get isAuthenticated => _user != null && _apiService.token != null;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get isSales => _user?.isSales ?? false;

  Future<void> checkAuthStatus() async {
    _isCheckingAuth = true;
    _isLoading = true;
    notifyListeners();

    try {
      await _apiService.init();
      if (_apiService.token != null) {
        final userData = await _apiService.getMe();
        _user = User.fromJson(userData);
      }
    } catch (_) {
      _user = null;
      await _apiService.setToken(null);
    } finally {
      _isCheckingAuth = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _apiService.login(email, password);
      _user = User.fromJson(res['user']);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _describeError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Ubah error teknis (timeout / socket) jadi pesan yang mudah dipahami.
  String _describeError(Object error) {
    final raw = error.toString().replaceAll('Exception: ', '');
    final lower = raw.toLowerCase();
    final isConnectionIssue =
        lower.contains('timeoutexception') ||
        lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('connection closed') ||
        lower.contains('connection reset');
    if (isConnectionIssue) {
      return 'Tidak dapat terhubung ke server (${_apiService.baseUrl}). '
          'Periksa koneksi internet atau ubah Pengaturan Server.';
    }
    return raw;
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    await _apiService.logout();
    _user = null;
    _isLoading = false;
    notifyListeners();
  }
}
