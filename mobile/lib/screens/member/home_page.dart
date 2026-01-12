import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/user_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class MemberHomePage extends ConsumerWidget {
  const MemberHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(
        body: EmptyState(title: 'Chưa đăng nhập'),
      );
    }

    final regStream =
        ref.watch(registrationRepoProvider).streamLatestRegistration(uid);

    // ✅ CHỈ STREAM USER HIỆN TẠI
    final userStream = ref.watch(userRepoProvider).streamUser(uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Trang chủ')),
      body: StreamBuilder(
        stream: regStream,
        builder: (context, regSnap) {
          if (regSnap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final reg = regSnap.data;

          return StreamBuilder<AppUser?>(
            stream: userStream,
            builder: (context, userSnap) {
              if (userSnap.connectionState == ConnectionState.waiting) {
                return const LoadingView();
              }

              final me = userSnap.data;
              if (me == null) {
                return const EmptyState(
                    title: 'Không tìm thấy thông tin hội viên');
              }

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  /// ===== TRẠNG THÁI GÓI TẬP =====
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 22,
                            child: Icon(Icons.fitness_center),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Trạng thái gói tập',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 6),
                                if (reg == null)
                                  const Text(
                                      'Bạn chưa đăng ký gói tập nào.')
                                else ...[
                                  Text('Hết hạn: ${Fmt.dt(reg.endAt)}'),
                                  Text(
                                    reg.endAt.isAfter(DateTime.now())
                                        ? 'Đang hoạt động'
                                        : 'Đã hết hạn',
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  /// ===== THÔNG TIN HỘI VIÊN + HẠNG =====
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // ✅ FIX OVERFLOW: Expanded + ellipsis
                              Expanded(
                                child: Text(
                                  'Xin chào, ${me.name} 👋',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                          fontWeight: FontWeight.w800),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _tierBadge(
                                  reg == null || reg.endAt.isBefore(DateTime.now())
                                      ? 'none'
                                      : me.tier,
                                ),

                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Hạng hội viên được xác định dựa trên gói tập bạn đăng ký.',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  /// ===== MENU =====
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: const Text('Lịch sử check-in'),
                      subtitle:
                          const Text('Xem những lần bạn đã check-in'),
                      onTap: () => context.go('/member/checkins'),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Card(
                    child: ListTile(
                      leading:
                          const Icon(Icons.calendar_month_outlined),
                      title: const Text('Lịch tập'),
                      subtitle:
                          const Text('Xem & đăng ký lịch tập'),
                      onTap: () => context.go('/member/schedule'),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// ===== BADGE HỘI VIÊN =====
 Widget _tierBadge(String tier) {
  switch (tier) {
    case 'diamond':
      return _buildBadge(
        icon: Icons.diamond,
        label: 'Kim cương',
        color: Colors.blueGrey,
      );
    case 'platinum':
      return _buildBadge(
        icon: Icons.workspace_premium,
        label: 'Bạch kim',
        color: Colors.grey,
      );
    case 'gold':
      return _buildBadge(
        icon: Icons.star,
        label: 'Vàng',
        color: Colors.amber,
      );
    default:
      // ✅ FIX: user chưa có gói
      return _buildBadge(
        icon: Icons.block,
        label: 'Chưa có gói',
        color: Colors.redAccent,
      );
  }
}


  Widget _buildBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Chip(
      avatar: Icon(icon, color: Colors.white, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      backgroundColor: color,
    );
  }
}
