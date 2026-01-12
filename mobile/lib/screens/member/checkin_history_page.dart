import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/checkin_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class CheckinHistoryPage extends ConsumerWidget {
  const CheckinHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(
        body: EmptyState(title: 'Chưa đăng nhập'),
      );
    }

    final stream =
        ref.watch(checkinRepoProvider).streamUserCheckins(uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử check-in')),
      body: StreamBuilder<List<Checkin>>( // ✅ FIX 1
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snap.data ?? <Checkin>[]; // ✅ FIX 2

          if (items.isEmpty) {
            return const EmptyState(title: 'Chưa có check-in nào');
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final c = items[i];

              return Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.check_circle_outline,
                    color: Colors.green,
                  ),
                  title: Text(Fmt.dt(c.at)),
                  subtitle:
                      Text('Xác nhận bởi admin: ${c.byAdminId}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
