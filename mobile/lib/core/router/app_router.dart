import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_keys.dart';

// MEMBER
import '../../screens/member/payment_history_page.dart';
import '../../screens/member/chat_page.dart';

// AUTH
import '../../screens/auth/login_page.dart';
import '../../screens/auth/register_page.dart';
import '../../screens/auth/forgot_password_page.dart';
import '../../screens/auth/gate_page.dart';

// MEMBER
import '../../screens/member/member_shell.dart';
import '../../screens/member/home_page.dart';
import '../../screens/member/packages_page.dart';
import '../../screens/member/package_detail_page.dart';
import '../../screens/member/schedule_page.dart';
import '../../screens/member/profile_page.dart';
import '../../screens/member/notifications_page.dart';
import '../../screens/member/checkin_history_page.dart';

// ADMIN
import '../../screens/admin/admin_shell.dart';
import '../../screens/admin/dashboard_page.dart';
import '../../screens/admin/members_manage_page.dart';
import '../../screens/admin/packages_manage_page.dart';
import '../../screens/admin/trainers_manage_page.dart';
import '../../screens/admin/schedules_manage_page.dart';
import '../../screens/admin/create_notification_page.dart';
import '../../screens/admin/payments_manage_page.dart';

import '../providers/auth_providers.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authService = ref.watch(authServiceProvider);

  return GoRouter(
    navigatorKey: rootNavKey,

    initialLocation: '/login',

    // ✅ Deeplink/custom scheme đôi khi làm GoRouter vào location lạ (/)
    // -> fallback về GatePage để khỏi "Page Not Found"
    errorBuilder: (context, state) => const GatePage(),

    refreshListenable: GoRouterRefreshStream(authService.authChanges()),

    redirect: (context, state) {
      final user = FirebaseAuth.instance.currentUser;

      final loc = state.matchedLocation;

      final isAuthPage =
          loc.startsWith('/login') || loc.startsWith('/register') || loc.startsWith('/forgot');

      // ✅ coi "/" như gate để deeplink không crash
      final isGate = (loc == '/gate' || loc == '/');

      // Not logged in -> only allow auth pages
      if (user == null) {
        return isAuthPage ? null : '/login';
      }

      // Logged in -> leave auth pages, go to gate to decide role
      if (isAuthPage) return '/gate';

      // Optional role quick protection
      final roleAsync = ref.read(userRoleProvider);
      final role = roleAsync.asData?.value;
      if (role != null) {
        final inMember = loc.startsWith('/member');
        final inAdmin = loc.startsWith('/admin');
        if (role == 'admin' && inMember) return '/admin/dashboard';
        if (role != 'admin' && inAdmin) return '/member/home';
      }

      // Stay in gate (and root) until it navigates
      if (isGate) return null;

      return null;
    },

    routes: [
      // ✅ ROOT route (tránh GoException khi deeplink mở vào "/")
      GoRoute(path: '/', builder: (c, s) => const GatePage()),

      // ===== AUTH =====
      GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterPage()),
      GoRoute(path: '/forgot', builder: (c, s) => const ForgotPasswordPage()),
      GoRoute(path: '/gate', builder: (c, s) => const GatePage()),

      // ===== MEMBER =====
      ShellRoute(
        builder: (context, state, child) => MemberShell(child: child),
        routes: [
          GoRoute(path: '/member/home', builder: (c, s) => const MemberHomePage()),
          GoRoute(path: '/member/packages', builder: (c, s) => const PackagesPage()),
          GoRoute(
            path: '/member/packages/detail',
            builder: (c, s) {
              final p = s.extra as dynamic;
              return PackageDetailPage(pack: p);
            },
          ),
          GoRoute(path: '/member/schedule', builder: (c, s) => const MemberSchedulePage()),
          GoRoute(path: '/member/payments', builder: (c, s) => const PaymentHistoryPage()),
          GoRoute(path: '/member/chat', builder: (c, s) => const ChatPage()),
          GoRoute(path: '/member/checkins', builder: (c, s) => const CheckinHistoryPage()),
          GoRoute(path: '/member/notifications', builder: (c, s) => const MemberNotificationsPage()),
          GoRoute(path: '/member/profile', builder: (c, s) => const MemberProfilePage()),
        ],
      ),

      // ===== ADMIN =====
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          GoRoute(path: '/admin/dashboard', builder: (c, s) => const AdminDashboardPage()),
          GoRoute(path: '/admin/members', builder: (c, s) => const MembersManagePage()),
          GoRoute(path: '/admin/packages', builder: (c, s) => const PackagesManagePage()),
          GoRoute(path: '/admin/trainers', builder: (c, s) => const TrainersManagePage()),
          GoRoute(path: '/admin/schedules', builder: (c, s) => const SchedulesManagePage()),
          GoRoute(path: '/admin/payments', builder: (c, s) => const PaymentsManagePage()),
          GoRoute(path: '/admin/notify', builder: (c, s) => const CreateNotificationPage()),
        ],
      ),
    ],
  );
});

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _sub = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
