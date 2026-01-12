import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../models/trainer_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class TrainersManagePage extends ConsumerWidget {
  const TrainersManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream =
        ref.watch(trainerRepoProvider).streamTrainers(onlyActive: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý HLV')),
      body: StreamBuilder<List<Trainer>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const EmptyState(
              title: 'Chưa có HLV',
              subtitle: 'Bấm + để tạo mới',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final t = items[i];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundImage: t.imageUrl.isNotEmpty
                        ? NetworkImage(t.imageUrl)
                        : null,
                    child: t.imageUrl.isEmpty
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(t.name),
                  subtitle: Text(
                    t.isActive ? 'Đang hoạt động' : 'Ngưng hoạt động',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        await _openEditor(context, ref, trainer: t);
                      } else if (v == 'delete') {
                        await ref
                            .read(trainerRepoProvider)
                            .deleteTrainer(t.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'edit', child: Text('Sửa')),
                      PopupMenuItem(
                          value: 'delete', child: Text('Xóa')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  // ================= CREATE / EDIT =================
  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    Trainer? trainer,
  }) async {
    final nameCtrl = TextEditingController(text: trainer?.name ?? '');
    final imageCtrl =
        TextEditingController(text: trainer?.imageUrl ?? '');
    bool active = trainer?.isActive ?? true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(trainer == null ? 'Tạo HLV' : 'Sửa HLV'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Tên HLV'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: imageCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL ảnh',
                    hintText: 'https://i.pravatar.cc/150?img=3',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: active,
                  onChanged: (v) => setState(() => active = v),
                  title: const Text('Đang hoạt động'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;

    final imageUrl = imageCtrl.text.trim().isEmpty
        ? 'https://i.pravatar.cc/150?img=5' // 👈 ảnh mặc định
        : imageCtrl.text.trim();

    if (trainer == null) {
      // CREATE
      await ref.read(trainerRepoProvider).createTrainer(
            name: nameCtrl.text.trim(),
            imageUrl: imageUrl,
          );
    } else {
      // UPDATE
      final t = Trainer(
        id: trainer.id,
        name: nameCtrl.text.trim(),
        imageUrl: imageUrl,
        isActive: active,
      );
      await ref.read(trainerRepoProvider).updateTrainer(t);
    }
  }
}
