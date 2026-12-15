import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../services/api_service.dart';
import '../../widgets/text_editing_controller_scope.dart';
import '../../widgets/update_dialog.dart';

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
  String _searchQuery = '';
  String _selectedFilterRole = 'all'; // 'all', 'superadmin', 'admin', 'sales'

  @override
  void initState() {
    super.initState();
    _loadUsers(forceRefresh: true);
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

  List<User> get _filteredUsers {
    return _users.where((user) {
      final matchesSearch = _searchQuery.isEmpty ||
          user.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          user.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (user.phone != null && user.phone!.contains(_searchQuery));

      if (!matchesSearch) return false;

      if (_selectedFilterRole == 'all') return true;
      if (_selectedFilterRole == 'superadmin') return user.isSuperAdmin;
      if (_selectedFilterRole == 'admin') return user.role == 'admin';
      if (_selectedFilterRole == 'sales') return user.isSales;
      return true;
    }).toList();
  }

  int get _totalCount => _users.length;
  int get _superAdminCount => _users.where((u) => u.isSuperAdmin).length;
  int get _adminCount => _users.where((u) => u.role == 'admin').length;
  int get _salesCount => _users.where((u) => u.isSales).length;

  Future<void> _showEditUserModal(User user) async {
    String selectedRole = user.role;
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: Colors.purple.shade800,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kelola Detail User',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Email: ${user.email}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Telp: ${user.phone ?? "-"}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(
                      labelText: 'Ubah Role User',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'sales',
                        child: Text('User (Sales)'),
                      ),
                      DropdownMenuItem(
                        value: 'admin',
                        child: Text('Admin'),
                      ),
                      DropdownMenuItem(
                        value: 'superadmin',
                        child: Text('Super Admin'),
                      ),
                    ],
                    onChanged: isSubmitting
                        ? null
                        : (val) {
                            if (val != null) {
                              setModalState(() => selectedRole = val);
                            }
                          },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.key_rounded, size: 16),
                label: const Text('Ganti Password'),
                onPressed: isSubmitting
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _showChangePasswordModal(user);
                      },
              ),
              ElevatedButton.icon(
                icon: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check, size: 16),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown.shade800,
                  foregroundColor: Colors.white,
                ),
                label: Text(isSubmitting ? 'Menyimpan...' : 'Simpan Role'),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setModalState(() => isSubmitting = true);
                        try {
                          await _apiService.updateAdminUser(user.id, {
                            'role': selectedRole,
                          });
                          if (mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Role "${user.name}" berhasil diubah menjadi ${selectedRole.toUpperCase()}!',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                            _loadUsers(forceRefresh: true);
                          }
                        } catch (e) {
                          setModalState(() => isSubmitting = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal memperbarui role: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showChangePasswordModal(User user) async {
    bool obscurePassword = true;
    bool obscureConfirm = true;
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const ['', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.key_rounded,
                      color: Colors.brown.shade800,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ganti Password',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Atur password baru untuk user',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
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
                    TextField(
                      controller: controllers[0],
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password Baru *',
                        hintText: 'Minimal 6 karakter',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            size: 20,
                          ),
                          onPressed: () => setModalState(
                            () => obscurePassword = !obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controllers[1],
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Konfirmasi Password Baru *',
                        hintText: 'Ulangi password baru',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_off
                                : Icons.visibility,
                            size: 20,
                          ),
                          onPressed: () => setModalState(
                            () => obscureConfirm = !obscureConfirm,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    isSubmitting ? 'Menyimpan...' : 'Simpan Password',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade800,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final newPassword = controllers[0].text.trim();
                          final confirmPassword = controllers[1].text.trim();

                          if (newPassword.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Password baru tidak boleh kosong.',
                                ),
                              ),
                            );
                            return;
                          }

                          if (newPassword.length < 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Password minimal 6 karakter.'),
                              ),
                            );
                            return;
                          }

                          if (newPassword != confirmPassword) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Konfirmasi password tidak cocok!',
                                ),
                              ),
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
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Password untuk "${user.name}" berhasil diubah!',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            setModalState(() => isSubmitting = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Gagal mengubah password: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAddUserModal() async {
    String selectedRole = 'sales';
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => TextEditingControllerScope(
        initialValues: const ['', '', '', ''],
        builder: (ctx, controllers) => StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return AlertDialog(
              title: const Text('Daftarkan User / Admin Baru'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: controllers[0],
                      enabled: !isSubmitting,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap *',
                        hintText: 'Budi Santoso',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controllers[1],
                      enabled: !isSubmitting,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Telepon (Phone) *',
                        hintText: '08123456789',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controllers[2],
                      enabled: !isSubmitting,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email *',
                        hintText: 'budi@bacco.test',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controllers[3],
                      enabled: !isSubmitting,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password *',
                        hintText: 'Minimal 6 karakter',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole,
                      decoration: const InputDecoration(labelText: 'Role User / Admin'),
                      items: const [
                        DropdownMenuItem(
                          value: 'sales',
                          child: Text('User (Sales)'),
                        ),
                        DropdownMenuItem(
                          value: 'admin',
                          child: Text('Admin'),
                        ),
                        DropdownMenuItem(
                          value: 'superadmin',
                          child: Text('Super Admin'),
                        ),
                      ],
                      onChanged: isSubmitting
                          ? null
                          : (val) {
                              if (val != null) {
                                setModalState(() => selectedRole = val);
                              }
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final name = controllers[0].text.trim();
                          final phone = controllers[1].text.trim();
                          final email = controllers[2].text.trim();
                          final password = controllers[3].text.trim();

                          if (name.isEmpty ||
                              phone.isEmpty ||
                              email.isEmpty ||
                              password.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Semua field wajib diisi.'),
                              ),
                            );
                            return;
                          }

                          if (password.length < 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Password minimal 6 karakter.'),
                              ),
                            );
                            return;
                          }

                          setModalState(() => isSubmitting = true);

                          try {
                            await _apiService.createSalesUser({
                              'name': name,
                              'phone': phone,
                              'email': email,
                              'password': password,
                              'role': selectedRole,
                            });
                            if (mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'User (${selectedRole.toUpperCase()}) berhasil didaftarkan!',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                              _loadUsers(forceRefresh: true);
                            }
                          } catch (e) {
                            debugPrint('Error create sales user: $e');
                            setModalState(() => isSubmitting = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Gagal mendaftarkan: ${e.toString().replaceAll('Exception: ', '')}',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.brown.shade800,
                    foregroundColor: Colors.white,
                  ),
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: Text(
                    isSubmitting ? 'Mendaftarkan...' : 'Daftarkan',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SuperAdmin & Manajemen User'),
        backgroundColor: Colors.brown.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.system_update_rounded),
            tooltip: 'Cek Pembaruan GitHub',
            onPressed: () => UpdateDialog.checkAndShow(context, manualCheck: true),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_rounded),
            tooltip: 'Tambah User / Admin / SuperAdmin',
            onPressed: _showAddUserModal,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Data',
            onPressed: () => _loadUsers(forceRefresh: true),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadUsers(forceRefresh: true),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // --- SuperAdmin Dashboard Summary Cards ---
                  Row(
                    children: [
                      Expanded(
                        child: _buildSummaryCard(
                          'Total User',
                          _totalCount.toString(),
                          Icons.people_alt_rounded,
                          Colors.brown.shade700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildSummaryCard(
                          'Super Admin',
                          _superAdminCount.toString(),
                          Icons.security_rounded,
                          Colors.purple.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSummaryCard(
                          'Admin Lain',
                          _adminCount.toString(),
                          Icons.admin_panel_settings_rounded,
                          Colors.indigo.shade800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildSummaryCard(
                          'Sales / User',
                          _salesCount.toString(),
                          Icons.person_rounded,
                          Colors.blue.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // --- Search Field ---
                  TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Cari nama, email, atau telepon...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                      fillColor: Colors.white,
                      filled: true,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // --- Filter Chips ---
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('Semua', 'all', Colors.grey.shade800),
                        const SizedBox(width: 6),
                        _buildFilterChip('Super Admin', 'superadmin', Colors.purple.shade800),
                        const SizedBox(width: 6),
                        _buildFilterChip('Admin', 'admin', Colors.indigo.shade800),
                        const SizedBox(width: 6),
                        _buildFilterChip('Sales', 'sales', Colors.blue.shade800),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Users List Header ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daftar Pengguna Sistem (${filtered.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                      if (_errorMessage != null)
                        Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.red, fontSize: 12),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // --- Users List ---
                  if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(40),
                      alignment: Alignment.center,
                      child: Text(
                        _errorMessage ?? 'Tidak ada pengguna ditemukan.',
                        style: TextStyle(color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ...filtered.map((user) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _showEditUserModal(user),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: user.isSuperAdmin
                                          ? Colors.purple.shade100
                                          : user.role == 'admin'
                                              ? Colors.indigo.shade100
                                              : Colors.blue.shade100,
                                      child: Icon(
                                        user.isSuperAdmin
                                            ? Icons.security_rounded
                                            : user.role == 'admin'
                                                ? Icons.admin_panel_settings
                                                : Icons.person,
                                        color: user.isSuperAdmin
                                            ? Colors.purple.shade800
                                            : user.role == 'admin'
                                                ? Colors.indigo.shade800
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
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: user.isSuperAdmin
                                                      ? Colors.purple.shade50
                                                      : user.role == 'admin'
                                                          ? Colors.indigo.shade50
                                                          : Colors.blue.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: user.isSuperAdmin
                                                        ? Colors.purple.shade200
                                                        : user.role == 'admin'
                                                            ? Colors.indigo.shade200
                                                            : Colors.blue.shade200,
                                                  ),
                                                ),
                                                child: Text(
                                                  user.role.toUpperCase(),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: user.isSuperAdmin
                                                        ? Colors.purple.shade800
                                                        : user.role == 'admin'
                                                            ? Colors.indigo.shade800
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
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 20,
                                      ),
                                      color: Colors.brown.shade700,
                                      tooltip: 'Kelola User',
                                      onPressed: () => _showEditUserModal(user),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String roleKey, Color color) {
    final isSelected = _selectedFilterRole == roleKey;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedFilterRole = roleKey),
      selectedColor: color,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
      ),
      backgroundColor: Colors.grey.shade200,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }
}
