import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = AntdInputController();
  final _passwordController = AntdInputController();
  final _serverUrlController = AntdInputController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  void _fillSample(String email, String password) {
    _emailController.text = email;
    _passwordController.text = password;
  }

  Future<void> _showServerSettings() async {
    final apiService = ApiService();
    _serverUrlController.text = apiService.baseUrl;

    await AntdDialog.show<void>(
      title: const Text('Pengaturan Server API'),
      content: StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return Column(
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
                  AntdTag(
                    color: AntdColor.primary,
                    round: true,
                    fill: _serverUrlController.text == ApiConstants.productionBaseUrl
                        ? AntdTagFill.solid
                        : AntdTagFill.outline,
                    onTap: () {
                      setDialogState(() {
                        _serverUrlController.text = ApiConstants.productionBaseUrl;
                      });
                    },
                    child: const Text(
                      'Production Web',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  AntdTag(
                    color: AntdColor.primary,
                    round: true,
                    fill: _serverUrlController.text.contains('10.0.2.2')
                        ? AntdTagFill.solid
                        : AntdTagFill.outline,
                    onTap: () {
                      setDialogState(() {
                        _serverUrlController.text = 'http://10.0.2.2:8000/api';
                      });
                    },
                    child: const Text(
                      'Android Emulator (10.0.2.2)',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  AntdTag(
                    color: AntdColor.primary,
                    round: true,
                    fill: _serverUrlController.text.contains('127.0.0.1')
                        ? AntdTagFill.solid
                        : AntdTagFill.outline,
                    onTap: () {
                      setDialogState(() {
                        _serverUrlController.text = 'http://127.0.0.1:8000/api';
                      });
                    },
                    child: const Text(
                      'Localhost (127.0.0.1)',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AntdInput(
                controller: _serverUrlController,
                clearable: false,
                keyboardType: TextInputType.url,
                placeholder: const Text('https://...'),
                style: AntdInputStyle(
                  bodyStyle: AntdBoxStyle(
                    color: Colors.white,
                    radius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade400),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      actions: [
        AntdDialogAction(
          title: const Text('Batal'),
          primary: false,
          onTap: (_) {},
        ),
        AntdDialogAction(
          title: const Text('Simpan'),
          primary: true,
          onTap: (_) async {
            final url = _serverUrlController.text.trim();
            await apiService.setBaseUrl(url);
            if (mounted) {
              setState(() {});
              AntdToast.show(
                'Server API diubah ke: $url',
                position: AntdToastPosition.bottom,
                toast: const AntdToast(type: AntdToastType.success),
              );
            }
          },
        ),
      ],
    );
  }

  bool _validateCredentials() {
    if (_emailController.text.isEmpty) {
      AntdToast.show(
        'Email wajib diisi',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
      return false;
    }
    if (_passwordController.text.isEmpty) {
      AntdToast.show(
        'Password wajib diisi',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
      return false;
    }
    return true;
  }

  Future<void> _handleLogin() async {
    if (!_validateCredentials()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.login(
      _emailController.text.trim(),
      _passwordController.text.trim(),
    );

    if (!success && mounted) {
      AntdToast.show(
        authProvider.errorMessage ?? 'Login gagal.',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final isLoading = context.select<AuthProvider, bool>(
      (provider) => provider.isLoading,
    );

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo / Header
                    // App Logo & Branding
                    AntdBox(
                      style: AntdBoxStyle(
                        radius: BorderRadius.circular(24),
                        shadows: [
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
                      AntdBox(
                        onTap: _showServerSettings,
                        style: AntdBoxStyle(
                          color: Colors.brown.shade100,
                          radius: BorderRadius.circular(12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 14,
                              color: Colors.brown.shade900,
                            ),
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
                            Icon(
                              Icons.edit,
                              size: 12,
                              color: Colors.brown.shade800,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),

                    // Login Form Card
                    AntdBox(
                      style: AntdBoxStyle(
                        color: token.colorBgContainer,
                        radius: BorderRadius.circular(16),
                        padding: const EdgeInsets.all(24.0),
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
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
                          AntdInput(
                            controller: _emailController,
                            clearable: false,
                            keyboardType: TextInputType.emailAddress,
                            placeholder: const Text('Email'),
                            prefix: const AntdIcon(icon: AntdIcons.user),
                            style: AntdInputStyle(
                              bodyStyle: AntdBoxStyle(
                                color: token.colorBgContainer,
                                radius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          AntdInput(
                            controller: _passwordController,
                            obscureText: true,
                            placeholder: const Text('Password'),
                            prefix: const AntdIcon(icon: AntdIcons.lock),
                            style: AntdInputStyle(
                              bodyStyle: AntdBoxStyle(
                                color: token.colorBgContainer,
                                radius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          AntdButton(
                            block: true,
                            loading: isLoading,
                            onTap: isLoading ? null : _handleLogin,
                            child: const Text(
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
                          AntdTag(
                            color: AntdColor.primary,
                            round: true,
                            fill: AntdTagFill.outline,
                            onTap: () =>
                                _fillSample('admin@bacco.test', 'password123'),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.admin_panel_settings,
                                  size: 16,
                                  color: Colors.purple,
                                ),
                                SizedBox(width: 4),
                                Text('Admin', style: TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                          AntdTag(
                            color: AntdColor.primary,
                            round: true,
                            fill: AntdTagFill.outline,
                            onTap: () =>
                                _fillSample('sales1@bacco.test', 'password123'),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person,
                                  size: 16,
                                  color: Colors.blue,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Sales 1 (Budi)',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          AntdTag(
                            color: AntdColor.primary,
                            round: true,
                            fill: AntdTagFill.outline,
                            onTap: () =>
                                _fillSample('sales2@bacco.test', 'password123'),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Sales 2 (Siti)',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (kDebugMode)
              Positioned(
                top: 8,
                right: 8,
                child: AntdIcon(
                  onTap: _showServerSettings,
                  child: const Icon(
                    Icons.settings_outlined,
                    color: Colors.brown,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
