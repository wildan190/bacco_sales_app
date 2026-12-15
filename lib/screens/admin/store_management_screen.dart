import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  final _searchController = TextEditingController();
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Toko'),
        content: Text(
          'Yakin ingin menghapus toko "${store.name}"? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final success = await storeProvider.deleteStore(store.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Toko "${store.name}" berhasil dihapus.'
              : storeProvider.errorMessage ?? 'Gagal menghapus toko.',
        ),
        backgroundColor: success ? Colors.green : Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeProvider = Provider.of<StoreProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Lokasi Toko'),
        backgroundColor: Colors.brown.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library_rounded),
            tooltip: 'Foto Kunjungan Sales',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminVisitGalleryScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_location_alt),
            tooltip: 'Tambah Toko via Peta',
            onPressed: () => _openStoreForm(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => storeProvider.loadStores(forceRefresh: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari toko, alamat, pemilik...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          Expanded(
            child: storeProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () =>
                        storeProvider.loadStores(forceRefresh: true),
                    child: storeProvider.stores.isEmpty
                        ? const Center(child: Text('Belum ada data toko.'))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                            itemCount: storeProvider.stores.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final store = storeProvider.stores[index];
                              return _StoreListTile(
                                store: store,
                                onEdit: () => _openStoreForm(store: store),
                                onDelete: () => _confirmDelete(store),
                              );
                            },
                          ),
                  ),
          ),
          if (storeProvider.lastStorePage > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    onPressed: storeProvider.currentStorePage > 1
                        ? () => storeProvider.goToStorePage(storeProvider.currentStorePage - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('Sebelumnya'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  Text(
                    'Hal ${storeProvider.currentStorePage} dari ${storeProvider.lastStorePage}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  OutlinedButton.icon(
                    onPressed: storeProvider.currentStorePage < storeProvider.lastStorePage
                        ? () => storeProvider.goToStorePage(storeProvider.currentStorePage + 1)
                        : null,
                    label: const Text('Berikutnya'),
                    icon: const Icon(Icons.chevron_right, size: 18),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
    final hasVisit = store.isVisited && store.visitedLabel != null;
    final subtitleLines = <String>[
      store.address,
      if (store.assignedSalesName != null) 'Sales: ${store.assignedSalesName}',
      if (store.ownerName != null)
        'Pemilik: ${store.ownerName}${store.phone != null ? ' • ${store.phone}' : ''}',
    ];

    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: ClipRRect(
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
        title: Text(
          store.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: Text(
                  store.visitedLabel!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade900,
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Aksi',
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: 'edit',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.edit_rounded, size: 20),
                title: Text('Edit'),
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_rounded, size: 20, color: Colors.red),
                title: Text('Hapus', style: TextStyle(color: Colors.red)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return CircleAvatar(
      radius: 26,
      backgroundColor: Colors.brown.shade100,
      child: Icon(Icons.store, color: Colors.brown.shade900),
    );
  }
}
