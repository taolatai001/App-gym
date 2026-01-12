import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/payment_model.dart';
import '../../models/package_model.dart';
import '../../widgets/loading_view.dart';

class PaymentHistoryPage extends ConsumerWidget {
  const PaymentHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Chưa đăng nhập')));
    }

    final paymentsStream = ref.watch(paymentRepoProvider).streamUserPayments(uid);
    final packagesStream = ref.watch(packageRepoProvider).streamPackages(onlyActive: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử thanh toán')),
      body: StreamBuilder<List<GymPackage>>(
        stream: packagesStream,
        builder: (context, pkgSnap) {
          if (pkgSnap.connectionState == ConnectionState.waiting && !pkgSnap.hasData) {
            return const LoadingView();
          }
          if (pkgSnap.hasError) {
            return Center(child: Text('Lỗi tải gói tập: ${pkgSnap.error}'));
          }

          final packages = pkgSnap.data ?? const <GymPackage>[];
          final packageMap = {for (final p in packages) p.id: p};

          return StreamBuilder<List<Payment>>(
            stream: paymentsStream,
            builder: (context, paySnap) {
              if (!paySnap.hasData) return const LoadingView();

              final items = paySnap.data!;
              if (items.isEmpty) {
                return const Center(child: Text('Chưa có giao dịch nào'));
              }

              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final p = items[i];
                  final packName = p.packageName ?? packageMap[p.packageId]?.name ?? p.packageId;
                  return _paymentTile(p, packName);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _paymentTile(Payment p, String packName) {
    final (color, text, icon) = switch (p.status) {
      'paid' => (Colors.green, 'Đã thanh toán', Icons.check_circle),
      'rejected' || 'failed' => (Colors.red, 'Thất bại', Icons.cancel),
      'canceled' => (Colors.grey, 'Đã hủy', Icons.block),
      'expired' => (Colors.redAccent, 'Hết hạn', Icons.timer_off),
      _ => (Colors.orange, 'Chờ thanh toán', Icons.hourglass_top),
    };

    final methodText = switch (p.method) {
      'momo' => 'MoMo',
      'cash' => 'Tiền mặt',
      'qr' => 'Tiền mặt', // dữ liệu cũ
      'manual' => 'Thủ công',
      _ => p.method,
    };

    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(
          packName,
          style: const TextStyle(fontWeight: FontWeight.w800),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '$methodText • ${Fmt.dt(p.createdAt)}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              Fmt.money(p.amount),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                text,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
