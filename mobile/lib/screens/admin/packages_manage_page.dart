import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../models/package_model.dart';
import '../../widgets/loading_view.dart';

class PackagesManagePage extends ConsumerWidget {
  const PackagesManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream =
        ref.watch(packageRepoProvider).streamPackages(onlyActive: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý gói tập'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Thêm gói',
            onPressed: () => _openForm(context, ref),
          ),
        ],
      ),
      body: StreamBuilder<List<GymPackage>>(
        stream: stream,
        builder: (context, snap) {
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có gói tập'));
          }

          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (_, i) {
              final p = items[i];
              return ListTile(
                title: Text(p.name),
                subtitle: Text(
                  '${_fmtMoney(p.price)} • ${p.duration} ngày',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () =>
                          _openForm(context, ref, pack: p),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () =>
                          _confirmDelete(context, ref, p),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// ================= ADD / EDIT =================
  void _openForm(BuildContext context, WidgetRef ref,
      {GymPackage? pack}) {
    final nameCtrl = TextEditingController(text: pack?.name ?? '');
    final priceCtrl =
        TextEditingController(text: pack?.price.toString() ?? '');
    final durationCtrl =
        TextEditingController(text: pack?.duration.toString() ?? '');

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(pack == null ? 'Thêm gói' : 'Sửa gói'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên gói'),
            ),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Giá'),
            ),
            TextField(
              controller: durationCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Thời hạn (ngày)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            child: const Text('Lưu'),
            onPressed: () async {
              final newPack = GymPackage(
                id: pack?.id ?? '',
                name: nameCtrl.text.trim(),
                price: int.tryParse(priceCtrl.text) ?? 0,
                duration: int.tryParse(durationCtrl.text) ?? 0,
                isActive: true,
              );

              if (pack == null) {
                await ref
                    .read(packageRepoProvider)
                    .createPackage(newPack);
              } else {
                await ref
                    .read(packageRepoProvider)
                    .updatePackage(newPack);
              }

              Navigator.pop(dialogContext);
            },
          ),
        ],
      ),
    );
  }

  /// ================= DELETE =================
  void _confirmDelete(
      BuildContext context, WidgetRef ref, GymPackage p) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa gói'),
        content: Text('Bạn chắc chắn muốn xóa "${p.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            child: const Text('Xóa'),
            onPressed: () async {
              await ref
                  .read(packageRepoProvider)
                  .deletePackage(p.id);
              Navigator.pop(dialogContext);
            },
          ),
        ],
      ),
    );
  }

  String _fmtMoney(int v) {
    return '${v.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    )} ₫';
  }
}
