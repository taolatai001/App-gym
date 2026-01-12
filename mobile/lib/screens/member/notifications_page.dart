import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class MemberNotificationsPage extends ConsumerWidget {
  const MemberNotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Scaffold(body: EmptyState(title: 'Chưa đăng nhập'));

    // role in users doc
    final roleFuture = ref.watch(userRepoProvider).getRole(uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: FutureBuilder<String>(
        future: roleFuture,
        builder: (context, roleSnap) {
          if (!roleSnap.hasData) return const LoadingView();
          final role = roleSnap.data ?? 'member';
          final stream = ref.watch(notificationRepoProvider).streamNotificationsForRole(role);

          return StreamBuilder(
            stream: stream,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const LoadingView();
              final items = snap.data ?? const [];
              if (items.isEmpty) return const EmptyState(title: 'Chưa có thông báo');

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final n = items[i];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.campaign_outlined),
                      title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${n.body}\n${Fmt.dt(n.createdAt)}'),
                      isThreeLine: true,
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
