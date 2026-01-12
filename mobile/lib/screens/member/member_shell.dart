import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/auth_providers.dart';

class MemberShell extends ConsumerWidget {
  final Widget child;
  const MemberShell({super.key, required this.child});

  /// ===== MAP LOCATION → INDEX =====
  int _indexFromLocation(String loc) {
    if (loc.startsWith('/member/home')) return 0;
    if (loc.startsWith('/member/packages')) return 1;
    if (loc.startsWith('/member/notifications')) return 2;
    if (loc.startsWith('/member/profile')) return 3;
    return 0;
  }

  /// ===== MAP INDEX → ROUTE =====
  void _goByIndex(BuildContext context, int i) {
    switch (i) {
      case 0:
        context.go('/member/home');
        break;
      case 1:
        context.go('/member/packages');
        break;
      case 2:
        context.go('/member/notifications');
        break;
      case 3:
        context.go('/member/profile');
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// 🔐 Nếu user là admin → đá sang admin
    final roleAsync = ref.watch(userRoleProvider);
    roleAsync.whenData((role) {
      if ((role ?? 'member').toLowerCase() == 'admin') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.go('/admin/dashboard');
        });
      }
    });

    final loc = GoRouterState.of(context).uri.toString();
    final idx = _indexFromLocation(loc);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => _goByIndex(context, i),
        destinations: const [
          /// HOME
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),

          /// PACKAGES
          NavigationDestination(
            icon: Icon(Icons.card_membership_outlined),
            selectedIcon: Icon(Icons.card_membership),
            label: 'Gói tập',
          ),

          /// NOTIFICATIONS
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Thông báo',
          ),

          /// PROFILE
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tôi',
          ),
        ],
      ),
    );
  }
}
