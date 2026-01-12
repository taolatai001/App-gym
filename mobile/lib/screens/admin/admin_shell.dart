import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/auth_providers.dart';

class AdminShell extends ConsumerWidget {
  final Widget child;
  const AdminShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// 🔐 Protect admin routes
    final roleAsync = ref.watch(userRoleProvider);
    roleAsync.whenData((role) {
      if ((role ?? 'member').toLowerCase() != 'admin') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.go('/member/home');
        });
      }
    });

    final loc = GoRouterState.of(context).uri.toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin'),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () => ref.read(authServiceProvider).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),

      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.red),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Gym Manager Admin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

            _item(context, Icons.dashboard_outlined, 'Dashboard', '/admin/dashboard', loc),
            _item(context, Icons.people_outline, 'Hội viên', '/admin/members', loc),
            _item(context, Icons.card_membership_outlined, 'Gói tập', '/admin/packages', loc),
            _item(context, Icons.sports_mma_outlined, 'Huấn luyện viên', '/admin/trainers', loc),
            _item(context, Icons.calendar_month_outlined, 'Lịch tập', '/admin/schedules', loc),

            /// ✅ MỚI: QUẢN LÝ THANH TOÁN
            _item(
              context,
              Icons.payments_outlined,
              'Thanh toán',
              '/admin/payments',
              loc,
            ),

            /// ❌ ĐÃ XOÁ: QUÉT QR CHECK-IN
            /// ❌ _item(context, Icons.qr_code_scanner, 'Quét QR Check-in', '/admin/scan', loc),

            _item(context, Icons.campaign_outlined, 'Tạo thông báo', '/admin/notify', loc),

            const Divider(),

            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Đăng xuất'),
              onTap: () async {
                Navigator.pop(context);
                await ref.read(authServiceProvider).signOut();
              },
            ),
          ],
        ),
      ),

      body: child,
    );
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    String path,
    String loc,
  ) {
    final selected = loc.startsWith(path);
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      selected: selected,
      onTap: () {
        Navigator.pop(context);
        context.go(path);
      },
    );
  }
}
