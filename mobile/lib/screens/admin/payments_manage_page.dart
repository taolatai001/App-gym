import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/loading_view.dart';
import '../../models/payment_model.dart';
import '../../models/package_model.dart';

class PaymentsManagePage extends ConsumerWidget {
  const PaymentsManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsStream = ref.watch(paymentRepoProvider).streamAllPayments();
    final packagesStream =
        ref.watch(packageRepoProvider).streamPackages(onlyActive: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý thanh toán')),
      body: StreamBuilder<List<GymPackage>>(
        stream: packagesStream,
        builder: (context, pkgSnap) {
          final packages = pkgSnap.data ?? const <GymPackage>[];
          final Map<String, GymPackage> packageMap = {
            for (final p in packages) p.id: p,
          };

          return StreamBuilder<List<Payment>>(
            stream: paymentsStream,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const LoadingView();
              }

              final items = snap.data ?? [];
              if (items.isEmpty) {
                return const Center(child: Text('Chưa có giao dịch nào'));
              }

              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (context, i) {
                  final p = items[i];
                  final packName = packageMap[p.packageId]?.name ?? p.packageId;

                  final methodText = switch (p.method) {
                    'momo' => 'MoMo',
                    'cash' => 'Tiền mặt',
                    'qr' => 'Tiền mặt', // dữ liệu cũ
                    'manual' => 'Thủ công',
                    _ => p.method,
                  };

                  return Card(
                    child: ListTile(
                      leading: _statusIcon(p.status),
                      title: FutureBuilder(
                        future: ref.read(userRepoProvider).getUserById(p.userId),
                        builder: (context, userSnap) {
                          if (!userSnap.hasData) {
                            return const Text('Đang tải user...');
                          }
                          final u = userSnap.data!;
                          return Text(
                            u.name.isNotEmpty ? u.name : p.userId,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          );
                        },
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('💰 ${Fmt.money(p.amount)}'),
                          Text('📦 Gói: $packName'),
                          Text('💳 PTTT: $methodText'),
                          Text(
                            '🕒 Tạo: ${Fmt.dt(p.createdAt)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (p.confirmedAt != null)
                            Text(
                              '✔ Xác nhận: ${Fmt.dt(p.confirmedAt!)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                        ],
                      ),
                      trailing: p.status == 'pending'
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Từ chối',
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  onPressed: () async {
                                    await ref.read(paymentRepoProvider).reject(p.id);
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Xác nhận',
                                  icon: const Icon(Icons.check, color: Colors.green),
                                  onPressed: () async {
                                    final pack = await ref
                                        .read(packageRepoProvider)
                                        .getPackageById(p.packageId);

                                    if (pack == null) return;

                                    await ref.read(paymentRepoProvider).markPaid(p.id);

                                    await ref
                                        .read(registrationRepoProvider)
                                        .mockPayAndRegister(
                                          uid: p.userId,
                                          pack: pack,
                                        );
                                  },
                                ),
                              ],
                            )
                          : _statusChip(p.status),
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

  Widget _statusIcon(String status) {
    switch (status) {
      case 'paid':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'rejected':
        return const Icon(Icons.cancel, color: Colors.red);
      default:
        return const Icon(Icons.hourglass_bottom, color: Colors.orange);
    }
  }

  Widget _statusChip(String status) {
    switch (status) {
      case 'paid':
        return const Chip(
          label: Text('Đã thanh toán'),
          backgroundColor: Colors.green,
        );
      case 'rejected':
        return const Chip(
          label: Text('Từ chối'),
          backgroundColor: Colors.redAccent,
        );
      default:
        return const Chip(
          label: Text('Chờ duyệt'),
          backgroundColor: Colors.orange,
        );
    }
  }
}
