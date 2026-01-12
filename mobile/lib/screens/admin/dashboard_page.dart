import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/providers/auth_providers.dart';
import '../../widgets/loading_view.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// ===== STREAM KPI =====
    final usersStream =
        ref.watch(userRepoProvider).streamUsers();

    final packagesStream =
        ref.watch(packageRepoProvider)
            .streamPackages(onlyActive: false);

    final todayCheckinsStream =
        ref.watch(checkinRepoProvider)
            .streamTodayCheckinsCount();

    final todaySchedulesStream =
        ref.watch(scheduleRepoProvider)
            .streamTodaySchedulesCount();

    final fullSchedulesStream =
        ref.watch(scheduleRepoProvider)
            .streamFullSchedulesCount();

    /// ✅ DOANH THU THEO THÁNG
    final monthlyRevenueStream =
        ref.watch(paymentRepoProvider)
            .streamMonthlyRevenue();

    return Scaffold(
      appBar: AppBar(title: const Text('Admin Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          /// ===== HÀNG 1: Users + Packages =====
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StreamBuilder(
                      stream: usersStream,
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const LoadingView();
                        }
                        final count =
                            (snap.data as List).length;
                        return _kpi(
                          'Hội viên',
                          count.toString(),
                          Icons.people_outline,
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StreamBuilder(
                      stream: packagesStream,
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const LoadingView();
                        }
                        final count =
                            (snap.data as List).length;
                        return _kpi(
                          'Gói tập',
                          count.toString(),
                          Icons.card_membership_outlined,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          /// ===== HÀNG 2: Check-in =====
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: StreamBuilder<int>(
                stream: todayCheckinsStream,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const LoadingView();
                  }
                  return _kpi(
                    'Check-in hôm nay',
                    snap.data.toString(),
                    Icons.qr_code_scanner,
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 10),

          /// ===== HÀNG 3: Schedule =====
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StreamBuilder<int>(
                      stream: todaySchedulesStream,
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const LoadingView();
                        }
                        return _kpi(
                          'Ca hôm nay',
                          snap.data.toString(),
                          Icons.calendar_month_outlined,
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: StreamBuilder<int>(
                      stream: fullSchedulesStream,
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const LoadingView();
                        }
                        return _kpi(
                          'Ca đã full',
                          snap.data.toString(),
                          Icons.event_busy,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          /// ===== DOANH THU THEO THÁNG =====
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: StreamBuilder<Map<String, int>>(
                stream: monthlyRevenueStream,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const LoadingView();
                  }

                  final data = snap.data!;
                  if (data.isEmpty) {
                    return const Text('Chưa có doanh thu');
                  }

                  return Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Doanh thu theo tháng',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...data.entries.map(
                        (e) => Padding(
                          padding:
                              const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text('📅 ${e.key}'),
                              Text(
                                _fmtMoney(e.value),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 20),

          /// ===== ĐĂNG XUẤT =====
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Đăng xuất'),
              onTap: () =>
                  ref.read(authServiceProvider).signOut(),
            ),
          ),
        ],
      ),
    );
  }

  /// ===== KPI WIDGET =====
  Widget _kpi(String title, String value, IconData icon) {
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          child: Icon(icon),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style:
                  const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        )
      ],
    );
  }

  /// ===== FORMAT MONEY =====
  String _fmtMoney(int value) {
    return '${value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    )} ₫';
  }
}
