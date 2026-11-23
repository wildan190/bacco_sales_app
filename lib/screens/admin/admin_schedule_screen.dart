import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';

import '../../config/antd_app_theme.dart';
import '../../models/visit_schedule.dart';
import '../../models/store.dart';
import '../../services/api_service.dart';

class AdminScheduleScreen extends StatefulWidget {
  const AdminScheduleScreen({super.key});

  @override
  State<AdminScheduleScreen> createState() => _AdminScheduleScreenState();
}

class _AdminScheduleScreenState extends State<AdminScheduleScreen> {
  final ApiService _apiService = ApiService();

  DateTime _selectedDate = DateTime.now();
  int? _filterUserId;
  List<Map<String, dynamic>> _salesUsers = [];
  List<VisitSchedule> _schedules = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSalesUsers();
    _loadSchedules();
  }

  Future<void> _loadSalesUsers() async {
    try {
      final list = await _apiService.getSalesDropdown();
      if (!mounted) return;
      setState(() => _salesUsers = List<Map<String, dynamic>>.from(list));
    } catch (_) {}
  }

  Future<void> _loadSchedules() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      final raw = await _apiService.getSchedules(
        date: dateStr,
        userId: _filterUserId,
      );
      if (!mounted) return;
      setState(() {
        _schedules = raw.map((e) => VisitSchedule.fromJson(e)).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _loadSchedules();
    }
  }

  Future<void> _deleteSchedule(VisitSchedule s) async {
    final confirm = await AntdDialog.confirm<bool>(
      Text('Hapus jadwal "${s.storeName}" pada ${s.scheduledDate}?'),
      title: const Text('Hapus Jadwal?'),
      confirm: const Text('Hapus'),
      cancel: const Text('Batal'),
      onConfirm: (close) => close(true),
      onCancel: (close) => close(false),
    );
    if (confirm != true || !mounted) return;

    try {
      await _apiService.deleteSchedule(s.id);
      await _loadSchedules();
      if (!mounted) return;
      AntdToast.show(
        'Jadwal berhasil dihapus',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.success),
      );
    } catch (e) {
      if (!mounted) return;
      AntdToast.show(
        e.toString().replaceAll('Exception: ', ''),
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
  }

  void _openCreateSheet() {
    AntdPopup(
      closeIcon: const AntdBox(),
      builder: (close, _) => _CreateScheduleSheet(
        salesUsers: _salesUsers,
        initialDate: _selectedDate,
        onCreated: _loadSchedules,
        onClose: () => close(),
      ),
    ).open<void>();
  }

  String get _dateLabel {
    final today = DateTime.now();
    if (_selectedDate.year == today.year &&
        _selectedDate.month == today.month &&
        _selectedDate.day == today.day) {
      return 'Hari Ini';
    }
    final months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${_selectedDate.day} ${months[_selectedDate.month]} ${_selectedDate.year}';
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);

    // Group by user
    final grouped = <String, List<VisitSchedule>>{};
    for (final s in _schedules) {
      final key = s.userName ?? 'Sales #${s.userId}';
      grouped.putIfAbsent(key, () => []).add(s);
    }

    // Resolve current sales filter label
    String filterLabel = 'Semua Sales';
    if (_filterUserId != null) {
      for (final u in _salesUsers) {
        if (u['id'] == _filterUserId) {
          filterLabel = u['name'] as String? ?? '-';
          break;
        }
      }
    }

    return Scaffold(
      backgroundColor: token.colorBgLayout,
      body: Stack(
        children: [
          Column(
            children: [
              AntdNavBar(
                title: const Text(
                  'Jadwal Kunjungan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                safeArea: AntdPosition.top,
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
                right: Align(
                  alignment: Alignment.centerRight,
                  child: AntdIcon(
                    icon: AntdIcons.loop,
                    style: const AntdIconStyle(color: Colors.white),
                    onTap: _loadSchedules,
                  ),
                ),
              ),

              // ── Filter Bar ────────────────────────────────────────────────
              AntdBox(
                style: const AntdBoxStyle(
                  color: BaccoColors.primaryDark,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                ),
                child: Row(
                  children: [
                    // Date picker chip
                    AntdBox(
                      style: AntdBoxStyle(
                        height: 44,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        color: Colors.white.withAlpha(30),
                        radius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withAlpha(80)),
                      ),
                      onTap: _pickDate,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AntdIcon(
                            icon: AntdIcons.calendar,
                            style: AntdIconStyle(color: Colors.white, size: 15),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _dateLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const AntdIcon(
                            icon: AntdIcons.down,
                            style: AntdIconStyle(color: Colors.white, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Sales filter
                    Expanded(
                      child: AntdBox(
                        style: AntdBoxStyle(
                          height: 44,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          color: Colors.white.withAlpha(30),
                          radius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withAlpha(80)),
                        ),
                        onTap: () {
                          AntdActionSheet.show(
                            [
                              AntdSheetAction(
                                title: const Text('Semua Sales'),
                                onTap: (_) {
                                  setState(() => _filterUserId = null);
                                  _loadSchedules();
                                },
                              ),
                              ..._salesUsers.map(
                                (u) => AntdSheetAction(
                                  title: Text(u['name'] as String? ?? '-'),
                                  onTap: (_) {
                                    setState(
                                      () => _filterUserId = u['id'] as int?,
                                    );
                                    _loadSchedules();
                                  },
                                ),
                              ),
                            ],
                            cancelText: const Text('Batal'),
                          );
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                filterLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const AntdIcon(
                              icon: AntdIcons.down,
                              style: AntdIconStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Stats Banner ──────────────────────────────────────────────
              if (_schedules.isNotEmpty)
                Container(
                  color: Colors.brown.shade50,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      _statChip(
                        label: 'Total',
                        value: '${_schedules.length}',
                        color: AntdColor.primary,
                      ),
                      const SizedBox(width: 8),
                      _statChip(
                        label: 'Selesai',
                        value: '${_schedules.where((s) => s.isCompleted).length}',
                        color: AntdColor.success,
                      ),
                      const SizedBox(width: 8),
                      _statChip(
                        label: 'Pending',
                        value:
                            '${_schedules.where((s) => s.status == 'pending').length}',
                        color: AntdColor.warning,
                      ),
                    ],
                  ),
                ),

              // ── List ──────────────────────────────────────────────────────
              Expanded(
                child: _isLoading
                    ? const Center(child: AntdLoading())
                    : _errorMessage != null
                    ? _buildError()
                    : _schedules.isEmpty
                    ? _buildEmpty()
                    : RefreshIndicator(
                        onRefresh: _loadSchedules,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                          itemCount: grouped.length,
                          itemBuilder: (_, i) {
                            final userName = grouped.keys.elementAt(i);
                            final items = grouped[userName]!;
                            return _buildUserGroup(userName, items);
                          },
                        ),
                      ),
              ),
            ],
          ),

          // ── Floating Create Button ──────────────────────────────────────
          Positioned(
            right: 16,
            bottom: 16,
            child: AntdButton(
              color: AntdColor.primary,
              icon: const AntdIcon(icon: AntdIcons.add),
              onTap: _openCreateSheet,
              child: const Text('Buat Jadwal'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip({
    required String label,
    required String value,
    required AntdColor color,
  }) {
    return AntdTag(
      color: color,
      round: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildUserGroup(String userName, List<VisitSchedule> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6, top: 4),
          child: Row(
            children: [
              AntdIcon(
                icon: AntdIcons.user,
                style: AntdIconStyle(size: 16, color: Colors.brown.shade700),
              ),
              const SizedBox(width: 6),
              Text(
                userName,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.brown.shade900,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${items.length} toko)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        ...items.map((s) => _buildScheduleCard(s)),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildScheduleCard(VisitSchedule s) {
    final statusColor = s.isCompleted
        ? Colors.green.shade600
        : s.status == 'cancelled'
        ? Colors.red.shade600
        : Colors.orange.shade600;
    final statusLabel = s.isCompleted
        ? 'Selesai'
        : s.status == 'cancelled'
        ? 'Dibatalkan'
        : 'Pending';
    final statusIcon = s.isCompleted
        ? AntdIcons.checkCircle
        : s.status == 'cancelled'
        ? AntdIcons.closeCircle
        : AntdIcons.clockCircle;
    final statusAntdColor = s.isCompleted
        ? AntdColor.success
        : s.status == 'cancelled'
        ? AntdColor.danger
        : AntdColor.warning;

    return Dismissible(
      key: Key('sched-${s.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const AntdIcon(
          icon: AntdIcons.delete,
          style: AntdIconStyle(color: Colors.white, size: 28),
        ),
      ),
      confirmDismiss: (_) async {
        await _deleteSchedule(s);
        return false; // we handle reload ourselves
      },
      child: AntdBox(
        style: AntdBoxStyle(
          margin: const EdgeInsets.only(bottom: 8),
          color: Colors.white,
          radius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          shadows: [
            BoxShadow(
              color: Colors.black.withAlpha(8),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: AntdBox(
          style: const AntdBoxStyle(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AntdBox(
                style: AntdBoxStyle(
                  size: 40,
                  alignment: Alignment.center,
                  radius: BorderRadius.circular(20),
                  color: Colors.brown.shade50,
                  textStyle: TextStyle(
                    color: Colors.brown.shade800,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                child: Text('${s.sequence}'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.storeName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.storeAddress,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (s.notes != null && s.notes!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Catatan: ${s.notes}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue.shade700,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AntdTag(
                    color: statusAntdColor,
                    round: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AntdIcon(
                          icon: statusIcon,
                          style: AntdIconStyle(size: 12, color: statusColor),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 2),
                  AntdIcon(
                    icon: AntdIcons.delete,
                    style: AntdIconStyle(
                      color: Colors.red.shade700,
                      size: 22,
                    ),
                    onTap: () => _deleteSchedule(s),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AntdIcon(
            icon: AntdIcons.exclamationCircle,
            style: AntdIconStyle(color: BaccoColors.danger, size: 60),
          ),
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: BaccoColors.danger),
          ),
          const SizedBox(height: 16),
          AntdButton(
            fill: AntdButtonFill.solid,
            onTap: _loadSchedules,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AntdIcon(
            icon: AntdIcons.calendar,
            style: AntdIconStyle(size: 72, color: Colors.grey.shade300),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada jadwal\nuntuk tanggal ini',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
          ),
          const SizedBox(height: 20),
          AntdButton(
            fill: AntdButtonFill.solid,
            icon: const AntdIcon(icon: AntdIcons.add),
            onTap: _openCreateSheet,
            child: const Text('Buat Jadwal'),
          ),
        ],
      ),
    );
  }
}

// ── Create Schedule Bottom Sheet ─────────────────────────────────────────────

class _CreateScheduleSheet extends StatefulWidget {
  final List<Map<String, dynamic>> salesUsers;
  final DateTime initialDate;
  final VoidCallback onCreated;
  final VoidCallback onClose;

  const _CreateScheduleSheet({
    required this.salesUsers,
    required this.initialDate,
    required this.onCreated,
    required this.onClose,
  });

  @override
  State<_CreateScheduleSheet> createState() => _CreateScheduleSheetState();
}

class _CreateScheduleSheetState extends State<_CreateScheduleSheet> {
  final ApiService _apiService = ApiService();
  final _notesController = TextEditingController();

  int? _selectedUserId;
  DateTime _selectedDate = DateTime.now();
  List<Store> _allStores = [];
  final Set<int> _selectedStoreIds = {};
  bool _isLoadingStores = true;
  bool _isSaving = false;
  String _storeSearch = '';

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _loadStores();
  }

  Future<void> _loadStores() async {
    try {
      final raw = await _apiService.getStores();
      if (!mounted) return;
      setState(() {
        _allStores = raw.map((e) => Store.fromJson(e)).toList();
        _isLoadingStores = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingStores = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _submit() async {
    if (_selectedUserId == null) {
      AntdToast.show(
        'Pilih sales terlebih dahulu',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.normal),
      );
      return;
    }
    if (_selectedStoreIds.isEmpty) {
      AntdToast.show(
        'Pilih minimal 1 toko',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.normal),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      await _apiService.bulkAssignSchedules({
        'user_id': _selectedUserId,
        'scheduled_date': dateStr,
        'store_ids': _selectedStoreIds.toList(),
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      });

      if (!mounted) return;
      widget.onClose();
      widget.onCreated();
      AntdToast.show(
        'Jadwal untuk ${_selectedStoreIds.length} toko berhasil dibuat',
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.success),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AntdToast.show(
        e.toString().replaceAll('Exception: ', ''),
        position: AntdToastPosition.bottom,
        toast: const AntdToast(type: AntdToastType.fail),
      );
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredStores = _storeSearch.isEmpty
        ? _allStores
        : _allStores
              .where(
                (s) =>
                    s.name.toLowerCase().contains(_storeSearch.toLowerCase()),
              )
              .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  const AntdIcon(
                    icon: AntdIcons.calendar,
                    style: AntdIconStyle(color: BaccoColors.primary),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Buat Jadwal Kunjungan',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  AntdIcon(
                    icon: AntdIcons.close,
                    style: AntdIconStyle(color: Colors.grey.shade600),
                    onTap: widget.onClose,
                  ),
                ],
              ),
            ),

            const AntdDivider(),

            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  // ── Pilih Sales ────────────────────────────────────
                  _sectionLabel('Pilih Sales Rep'),
                  AntdBox(
                    style: AntdBoxStyle(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      border: Border.all(color: Colors.grey.shade300),
                      radius: BorderRadius.circular(10),
                    ),
                    onTap: () {
                      AntdActionSheet.show(
                        widget.salesUsers
                            .map(
                              (u) => AntdSheetAction(
                                title: Text(
                                  u['name'] as String? ?? '-',
                                  style: const TextStyle(fontSize: 14),
                                ),
                                onTap: (_) {
                                  setState(() => _selectedUserId = u['id'] as int?);
                                },
                              ),
                            )
                            .toList(),
                        cancelText: const Text('Batal'),
                      );
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Text(
                              _selectedUserId == null ? '-- Pilih sales --' : _selectedSalesLabel(),
                              style: TextStyle(
                                fontSize: 13,
                                color: _selectedUserId == null ? Colors.grey.shade600 : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        const AntdIcon(icon: AntdIcons.down),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Pilih Tanggal ──────────────────────────────────
                  _sectionLabel('Tanggal Kunjungan'),
                  AntdBox(
                    style: AntdBoxStyle(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      border: Border.all(color: Colors.grey.shade300),
                      radius: BorderRadius.circular(10),
                    ),
                    onTap: _pickDate,
                    child: Row(
                      children: [
                        const AntdIcon(
                          icon: AntdIcons.calendar,
                          style: AntdIconStyle(
                            color: BaccoColors.primary,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.grey.shade500,
                          size: 18,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Catatan ────────────────────────────────────────
                  _sectionLabel('Catatan (opsional)'),
                  AntdTextArea(
                    value: _notesController.text,
                    maxLines: 2,
                    showCount: false,
                    placeholder: const Text('Misal: Prioritas toko baru...'),
                    onChange: (v) => _notesController.text = v ?? '',
                  ),

                  const SizedBox(height: 16),

                  // ── Pilih Toko ─────────────────────────────────────
                  Row(
                    children: [
                      _sectionLabel('Pilih Toko'),
                      const Spacer(),
                      if (_selectedStoreIds.isNotEmpty) ...[
                        Text(
                          '${_selectedStoreIds.length} dipilih',
                          style: const TextStyle(
                            fontSize: 12,
                            color: BaccoColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            setState(() => _selectedStoreIds.clear());
                          },
                          child: Text(
                            'Hapus Pilihan',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ] else if (_allStores.isNotEmpty) ...[
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedStoreIds.addAll(
                                _allStores.map((s) => s.id),
                              );
                            });
                          },
                          child: const Text(
                            'Pilih Semua',
                            style: TextStyle(
                              fontSize: 11,
                              color: BaccoColors.primary,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  AntdInput(
                    value: _storeSearch,
                    placeholder: const Text('Cari nama toko...'),
                    prefix: const AntdIcon(
                      icon: AntdIcons.search,
                      style: AntdIconStyle(size: 20),
                    ),
                    onChange: (v) => setState(() => _storeSearch = v ?? ''),
                  ),
                  const SizedBox(height: 8),
                  _isLoadingStores
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: AntdLoading(),
                          ),
                        )
                      : AntdBox(
                          style: AntdBoxStyle(
                            constraints: const BoxConstraints(maxHeight: 300),
                            border: Border.all(color: Colors.grey.shade200),
                            radius: BorderRadius.circular(10),
                          ),
                          child: ListView.separated(
                            primary: false,
                            shrinkWrap: true,
                            physics: const ClampingScrollPhysics(),
                            itemCount: filteredStores.length,
                            separatorBuilder: (context, index) =>
                                const AntdDivider(),
                            itemBuilder: (_, i) {
                              final store = filteredStores[i];
                              final isSelected = _selectedStoreIds.contains(
                                store.id,
                              );
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: AntdCheckbox(
                                  value: isSelected,
                                  extra: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        store.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        store.address,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                  onChange: (val) {
                                    setState(() {
                                      if (val == true) {
                                        _selectedStoreIds.add(store.id);
                                      } else {
                                        _selectedStoreIds.remove(store.id);
                                      }
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                  const SizedBox(height: 24),

                  // ── Submit Button ──────────────────────────────────
                  AntdButton(
                    block: true,
                    color: AntdColor.primary,
                    loading: _isSaving,
                    onTap: _isSaving ? null : _submit,
                    child: Text(
                      _selectedStoreIds.isEmpty
                          ? 'Buat Jadwal'
                          : 'Buat Jadwal (${_selectedStoreIds.length} Toko)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _selectedSalesLabel() {
    for (final u in widget.salesUsers) {
      if (u['id'] == _selectedUserId) {
        return u['name'] as String? ?? '-';
      }
    }
    return '-- Pilih sales --';
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }
}
