import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../models/user_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class MembersManagePage extends ConsumerWidget {
  const MembersManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(userRepoProvider).streamUsers();

    return Scaffold(
      body: StreamBuilder<List<AppUser>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const EmptyState(title: 'Chưa có người dùng');
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final u = items[i];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
                    ),
                  ),
                  title: Text(u.name.isEmpty ? '(no name)' : u.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Role: ${u.role}'),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Text(
                            'Tier: ',
                            style: TextStyle(fontSize: 12),
                          ),
                          _tierChip(u.tier),
                        ],
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'admin') {
                        await ref.read(userRepoProvider).setRole(u.id, 'admin');
                      } else if (v == 'member') {
                        await ref.read(userRepoProvider).setRole(u.id, 'member');
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'admin', child: Text('Set Admin')),
                      PopupMenuItem(value: 'member', child: Text('Set Member')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Hiển thị hạng hội viên (CÁCH 1)
  Widget _tierChip(String tier) {
    Color color;
    switch (tier) {
      case 'diamond':
        color = Colors.blue;
        break;
      case 'platinum':
        color = Colors.purple;
        break;
      default:
        color = Colors.orange;
    }

    return Chip(
      label: Text(
        tier.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: color,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    );
  }
}
