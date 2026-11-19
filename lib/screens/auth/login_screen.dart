import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/text_editing_controller_scope.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _fillSample(String email, String password) {
    _emailController.text = email;
    _passwordController.text = password;
  }

  Future<void> _showServerSettings() async {
    final apiService = ApiService();

    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: [apiService.baseUrl],
        builder: (dialogCtx, controllers) => AlertDialog(
          title: const Text('Pengaturan Server API'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih preset server atau masukkan URL kustom:',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Production Web', style: TextStyle(fontSize: 11)),
                      selected: controllers[0].text == ApiConstants.productionBaseUrl,
                      onSelected: (_) {
                        setState(() {
                          controllers[0].text = ApiConstants.productionBaseUrl;
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Android Emulator (10.0.2.2)', style: TextStyle(fontSize: 11)),
                      selected: controllers[0].text.contains('10.0.2.2'),
                      onSelected: (_) {
                        setState(() {
                          controllers[0].text = 'http://10.0.2.2:8000/api';
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Localhost (127.0.0.1)', style: TextStyle(fontSize: 11)),
                      selected: controllers[0].text.contains('127.0.0.1'),
                      onSelected: (_) {
                        setState(() {
                          controllers[0].text = 'http://127.0.0.1:8000/api';
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controllers[0],
                  decoration: const InputDecoration(
                    labelText: 'Base URL Server API',
                    border: OutlineInputBorder(),
                    hintText: 'https://...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final url = controllers[0].text.trim();
                await apiService.setBaseUrl(url);
                if (mounted) {
                  setState(() {});
                  Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Server API diubah ke: $url')),
                  );
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.login(
      _emailController.text.trim(),
      _passwordController.text.trim(),
    );

    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Login gagal.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<AuthProvider, bool>(
      (provider) => provider.isLoading,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5F0),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (kDebugMode)
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: Colors.brown),
              tooltip: 'Pengaturan Server API',
              onPressed: _showServerSettings,
            ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo / Header
              // App Logo & Branding
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.brown.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    width: 90,
                    height: 90,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'BACCO KANVAS',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Colors.brown.shade900,
                ),
              ),
              const Text(
                'Sistem Distribusi & Penjualan Kanvas Rokok',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _showServerSettings,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.link_rounded, size: 14, color: Colors.brown.shade900),
                        const SizedBox(width: 4),
                        Text(
                          'API: ${ApiService().baseUrl}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.brown.shade900,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.edit, size: 12, color: Colors.brown.shade800),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),

              // Login Form Card
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Masuk Akun',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Email',
                            prefixIcon: const Icon(Icons.email_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) => v == null || v.isEmpty
                              ? 'Email wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (v) => v == null || v.isEmpty
                              ? 'Password wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: isLoading ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.brown.shade800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'MASUK',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (kDebugMode) ...[
                const SizedBox(height: 24),
                // Quick Account Selector
                const Text(
                  'Akun Demo Tersedia:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ActionChip(
                      avatar: const Icon(
                        Icons.admin_panel_settings,
                        size: 16,
                        color: Colors.purple,
                      ),
                      label: const Text('Admin', style: TextStyle(fontSize: 12)),
                      onPressed: () =>
                          _fillSample('admin@bacco.test', 'password123'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.person,
                        size: 16,
                        color: Colors.blue,
                      ),
                      label: const Text(
                        'Sales 1 (Budi)',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () =>
                          _fillSample('sales1@bacco.test', 'password123'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.person,
                        size: 16,
                        color: Colors.green,
                      ),
                      label: const Text(
                        'Sales 2 (Siti)',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () =>
                          _fillSample('sales2@bacco.test', 'password123'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
