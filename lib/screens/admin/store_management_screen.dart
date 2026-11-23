import 'dart:async';

import 'package:antd_flutter_mobile/index.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/antd_app_theme.dart';
import '../../models/store.dart';
import '../../providers/store_provider.dart';
import 'admin_visit_gallery_screen.dart';
import 'store_form_screen.dart';

class StoreManagementScreen extends StatefulWidget {
  const StoreManagementScreen({super.key});

  @override
  State<StoreManagementScreen> createState() => _StoreManagementScreenState();
}

class _StoreManagementScreenState extends State<StoreManagementScreen> {
  final _searchController = AntdInputController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StoreProvider>(context, listen: false).loadStores();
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
      Provider.of<StoreProvider>(
        context,
        listen: false,
      ).loadStores(search: query.trim());
    });
  }

  void _openStoreForm({Store? store}) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoreFormScreen(storeToEdit: store)),
    );
  }

  Future<void> _confirmDelete(Store store) async {
    final confirmed = await AntdDialog.confirm<bool>(
      Text(
        'Yakin ingin menghapus toko "${store.name}"? Tindakan ini tidak dapat dibatalkan.',
      ),
      title: const Text('Hapus Toko'),
      confirm: const Text('Hapus'),
      cancel: const Text('Batal'),
      onConfirm: (close) => close(true),
      onCancel: (close) => close(false),
    );

    if (confirmed != true || !mounted) return;

    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final success = await storeProvider.deleteStore(store.id);
    if (!mounted) return;

    AntdToast.show(
      success
          ? 'Toko "${store.name}" berhasil dihapus.'
          : storeProvider.errorMessage ?? 'Gagal menghapus toko.',
      position: AntdToastPosition.bottom,
      toast: AntdToast(
        type: success ? AntdToastType.success : AntdToastType.fail,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final storeProvider = Provider.of<StoreProvider>(context);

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
            title: const Text('Kelola Lokasi Toko'),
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
            right: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AntdIcon(
                  icon: AntdIcons.pictures,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AdminVisitGalleryScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                AntdIcon(
                  icon: AntdIcons.add,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => _openStoreForm(),
                ),
                const SizedBox(width: 10),
                AntdIcon(
                  icon: AntdIcons.loop,
                  style: const AntdIconStyle(color: Colors.white),
                  onTap: () => storeProvider.loadStores(forceRefresh: true),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: AntdInput(
                    controller: _searchController,
                    placeholder: const Text('Cari toko, alamat, pemilik...'),
                    prefix: const AntdIcon(icon: AntdIcons.search),
                    onChange: (v) => _onSearchChanged(v ?? ''),
                    style: AntdInputStyle(
                      bodyStyle: AntdBoxStyle(
                        color: token.colorBgContainer,
                        radius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: storeProvider.isLoading
                      ? const Center(child: AntdLoading())
                      : RefreshIndicator(
                          onRefresh: () =>
                              storeProvider.loadStores(forceRefresh: true),
                          child: storeProvider.stores.isEmpty
                              ? const Center(
                                  child: AntdEmpty(
                                    description: Text('Belum ada data toko.'),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    12,
                                  ),
                                  itemCount: storeProvider.stores.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final store = storeProvider.stores[index];
                                    return _StoreListTile(
                                      store: store,
                                      onEdit: () =>
                                          _openStoreForm(store: store),
                                      onDelete: () => _confirmDelete(store),
                                    );
                                  },
                                ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreListTile extends StatelessWidget {
  const _StoreListTile({
    required this.store,
    required this.onEdit,
    required this.onDelete,
  });

  final Store store;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final token = AntdTheme.ofToken(context);
    final hasVisit = store.isVisited && store.visitedLabel != null;
    final subtitleLines = <String>[
      store.address,
      if (store.assignedSalesName != null) 'Sales: ${store.assignedSalesName}',
      if (store.ownerName != null)
        'Pemilik: ${store.ownerName}${store.phone != null ? ' • ${store.phone}' : ''}',
    ];

    return AntdBox(
      style: AntdBoxStyle(
        color: token.colorBgContainer,
        radius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: store.photoUrl != null
                ? Image.network(
                    store.photoUrl!,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    cacheWidth: 104,
                    filterQuality: FilterQuality.low,
                    errorBuilder: (ctx, obj, e) => _placeholder(),
                  )
                : _placeholder(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  store.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  subtitleLines.first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                if (subtitleLines.length > 1)
                  Text(
                    subtitleLines.sublist(1).join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                if (hasVisit) ...[
                  const SizedBox(height: 4),
                  AntdTag(
                    color: AntdColor.success,
                    fill: AntdTagFill.outline,
                    round: true,
                    child: Text(
                      store.visitedLabel!,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          AntdIcon(
            icon: AntdIcons.more,
            style: AntdIconStyle(color: Colors.grey.shade700, size: 22),
            onTap: () => _showActions(context),
          ),
        ],
      ),
    );
  }

  void _showActions(BuildContext context) {
    AntdActionSheet.show(
      [
        AntdSheetAction(
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AntdIcon(icon: AntdIcons.editFill),
              SizedBox(width: 8),
              Text('Edit'),
            ],
          ),
          onTap: (_) => onEdit(),
        ),
        AntdSheetAction(
          danger: true,
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AntdIcon(icon: AntdIcons.delete),
              SizedBox(width: 8),
              Text('Hapus'),
            ],
          ),
          onTap: (_) => onDelete(),
        ),
      ],
      cancelText: const Text('Batal'),
    );
  }

  Widget _placeholder() {
    return AntdBox(
      style: AntdBoxStyle(
        size: 52,
        alignment: Alignment.center,
        radius: BorderRadius.circular(26),
        color: Colors.brown.shade100,
      ),
      child: Icon(Icons.store, color: Colors.brown.shade900),
    );
  }
}
