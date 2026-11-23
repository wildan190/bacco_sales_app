import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';

import '../../config/antd_app_theme.dart';
import '../../models/user.dart';
import '../../services/api_service.dart';
import '../../widgets/text_editing_controller_scope.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final ApiService _apiService = ApiService();

  List<User> _users = [];
  bool _isLoading = false;
  String? _errorMessage;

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
    _loadUsers();
  }

  Future<void> _loadUsers({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final rawList = await _apiService.getAdminUsers(
        forceRefresh: forceRefresh,
      );
      setState(() {
        _users = rawList
            .map((i) => User.fromJson(i as Map<String, dynamic>))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _showChangePasswordModal(User user) async {
    bool isSubmitting = false;

    await AntdDialog(
      title: Row(
        children: [
          AntdBox(
            style: AntdBoxStyle(
              padding: const EdgeInsets.all(8),
              color: Colors.brown.shade50,
              radius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.key_rounded, color: Colors.brown.shade800),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ganti Password',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Atur password baru untuk sales',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const ['', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AntdBox(
                  style: AntdBoxStyle(
                    padding: const EdgeInsets.all(10),
                    color: Colors.grey.shade100,
                    radius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.account_circle,
                        size: 20,
                        color: Colors.grey.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${user.name} (${user.email})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Password Baru *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[0].text,
                  obscureText: true,
                  placeholder: const Text('Minimal 6 karakter'),
                  onChange: (v) => controllers[0].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Konfirmasi Password Baru *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[1].text,
                  obscureText: true,
                  placeholder: const Text('Ulangi password baru'),
                  onChange: (v) => controllers[1].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AntdButton(
                        fill: AntdButtonFill.none,
                        onTap: isSubmitting ? null : () => close(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AntdButton(
                        color: AntdColor.primary,
                        loading: isSubmitting,
                        icon: const AntdIcon(icon: AntdIcons.check),
                        onTap: isSubmitting
                            ? null
                            : () async {
                                final newPassword = controllers[0].text.trim();
                                final confirmPassword = controllers[1].text
                                    .trim();

                                if (newPassword.isEmpty) {
                                  AntdToast.show(
                                    'Password baru tidak boleh kosong.',
                                  );
                                  return;
                                }

                                if (newPassword.length < 6) {
                                  AntdToast.show(
                                    'Password minimal 6 karakter.',
                                  );
                                  return;
                                }

                                if (newPassword != confirmPassword) {
                                  AntdToast.show(
                                    'Konfirmasi password tidak cocok!',
                                  );
                                  return;
                                }

                                setModalState(() => isSubmitting = true);

                                try {
                                  await _apiService.changeSalesPassword(
                                    user.id,
                                    newPassword,
                                  );
                                  if (mounted) {
                                    close();
                                    AntdToast.show(
                                      'Password untuk "${user.name}" berhasil diubah!',
                                      position: AntdToastPosition.bottom,
                                      toast: const AntdToast(
                                        type: AntdToastType.success,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setModalState(() => isSubmitting = false);
                                  if (mounted) {
                                    AntdToast.show(
                                      'Gagal mengubah password: $e',
                                      position: AntdToastPosition.bottom,
                                      toast: const AntdToast(
                                        type: AntdToastType.fail,
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(
                          isSubmitting ? 'Menyimpan...' : 'Simpan Password',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ).open<void>();
  }

  Future<void> _showAddUserModal() async {
    String selectedRole = 'sales';

    await AntdDialog(
      title: const Text('Daftarkan User Baru'),
      builder: (close, _) => TextEditingControllerScope(
        initialValues: const ['', '', '', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Nama Lengkap *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[0].text,
                  placeholder: const Text('Budi Santoso'),
                  onChange: (v) => controllers[0].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Nomor Telepon (Phone) *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[1].text,
                  keyboardType: TextInputType.phone,
                  placeholder: const Text('08123456789'),
                  onChange: (v) => controllers[1].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Email *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[2].text,
                  keyboardType: TextInputType.emailAddress,
                  placeholder: const Text('budi@bacco.test'),
                  onChange: (v) => controllers[2].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Password *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdInput(
                  value: controllers[3].text,
                  obscureText: true,
                  placeholder: const Text('Minimal 6 karakter'),
                  onChange: (v) => controllers[3].text = v ?? '',
                  style: _dialogInputStyle,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Role User',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                AntdBox(
                  style: AntdBoxStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    radius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  onTap: () {
                    AntdActionSheet.show(
                      [
                        AntdSheetAction(
                          title: const Text('User (Sales)'),
                          onTap: (_) =>
                              setModalState(() => selectedRole = 'sales'),
                        ),
                        AntdSheetAction(
                          title: const Text('Admin'),
                          onTap: (_) =>
                              setModalState(() => selectedRole = 'admin'),
                        ),
                      ],
                      cancelText: const Text('Batal'),
                    );
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectedRole == 'admin' ? 'Admin' : 'User (Sales)',
                        ),
                      ),
                      const AntdIcon(icon: AntdIcons.down),
                    ],
                  ),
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
                          final phone = controllers[1].text.trim();
                          final email = controllers[2].text.trim();
                          final password = controllers[3].text.trim();

                          if (name.isEmpty ||
                              phone.isEmpty ||
                              email.isEmpty ||
                              password.isEmpty) {
                            AntdToast.show('Semua field wajib diisi.');
                            return;
                          }

                          close();
                          try {
                            await _apiService.createSalesUser({
                              'name': name,
                              'phone': phone,
                              'email': email,
                              'password': password,
                              'role': selectedRole,
                            });
                            if (mounted) {
                              AntdToast.show(
                                'User berhasil didaftarkan!',
                                position: AntdToastPosition.bottom,
                                toast: const AntdToast(
                                  type: AntdToastType.success,
                                ),
                              );
                            }
                            _loadUsers();
                          } catch (e) {
                            if (mounted) {
                              AntdToast.show(
                                'Gagal: $e',
                                position: AntdToastPosition.bottom,
                                toast: const AntdToast(
                                  type: AntdToastType.fail,
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('Daftarkan'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ).open<void>();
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
            title: const Text('Kelola User & Sales'),
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AntdIcon(
                  onTap: _showAddUserModal,
                  child: const Icon(Icons.person_add, color: Colors.white),
                ),
                const SizedBox(width: 10),
                AntdIcon(
                  icon: AntdIcons.loop,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => _loadUsers(forceRefresh: true),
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
          Expanded(
            child: _isLoading
                ? const Center(child: AntdLoading())
                : RefreshIndicator(
                    onRefresh: () => _loadUsers(forceRefresh: true),
                    child: _users.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.15,
                              ),
                              AntdEmpty(
                                description: Text(
                                  _errorMessage ?? 'Belum ada user.',
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _users.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final user = _users[index];

                              return AntdBox(
                                style: AntdBoxStyle(
                                  color: token.colorBgContainer,
                                  radius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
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
                                onTap: () => _showChangePasswordModal(user),
                                child: Row(
                                  children: [
                                    AntdBox(
                                      style: AntdBoxStyle(
                                        size: 44,
                                        alignment: Alignment.center,
                                        radius: BorderRadius.circular(22),
                                        color: user.isAdmin
                                            ? Colors.purple.shade100
                                            : Colors.blue.shade100,
                                      ),
                                      child: Icon(
                                        user.isAdmin
                                            ? Icons.admin_panel_settings
                                            : Icons.person,
                                        color: user.isAdmin
                                            ? Colors.purple.shade800
                                            : Colors.blue.shade800,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  user.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              AntdBox(
                                                style: AntdBoxStyle(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  color: user.isAdmin
                                                      ? Colors.purple.shade50
                                                      : Colors.blue.shade50,
                                                  radius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: user.isAdmin
                                                        ? Colors
                                                              .purple
                                                              .shade200
                                                        : Colors.blue.shade200,
                                                  ),
                                                ),
                                                child: Text(
                                                  user.role.toUpperCase(),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: user.isAdmin
                                                        ? Colors
                                                              .purple
                                                              .shade800
                                                        : Colors.blue.shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            user.email,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          Text(
                                            'Telp: ${user.phone ?? "-"}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    AntdButton(
                                      fill: AntdButtonFill.outline,
                                      size: AntdSize.small,
                                      color: AntdColor.primary,
                                      icon: const AntdIcon(
                                        icon: AntdIcons.key,
                                        style: AntdIconStyle(size: 16),
                                      ),
                                      onTap: () =>
                                          _showChangePasswordModal(user),
                                      child: const Text('Password'),
                                    ),
                                  ],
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
