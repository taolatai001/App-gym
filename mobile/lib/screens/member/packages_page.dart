import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/package_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class PackagesPage extends ConsumerWidget {
  const PackagesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(packageRepoProvider).streamPackages(onlyActive: true);

    return Scaffold(
      appBar: AppBar(title: const Text('Gói tập')),
      body: StreamBuilder<List<GymPackage>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const EmptyState(title: 'Chưa có gói tập nào');
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final p = items[i];

              return Card(
                child: ListTile(
                  leading: const Icon(Icons.card_membership),
                  title: Text(p.name),
                  subtitle: Text(
                    '${Fmt.money(p.price)} • ${p.duration} ngày',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.push('/member/packages/detail', extra: p),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
