import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/auth_providers.dart';
import '../../widgets/loading_view.dart';

/// A small decision page that waits for FirebaseAuth + role to be ready,
/// then routes to the correct shell (member/admin).
///
/// This prevents the common "login success but UI not moving" and "black screen"
/// issues when role loads slower than auth.
class GatePage extends ConsumerWidget {
  const GatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);

    return Scaffold(
      body: SafeArea(
        child: auth.when(
          loading: () => const LoadingView(text: 'Đang kiểm tra đăng nhập...'),
          error: (e, _) => _ErrorView(
            message: 'Lỗi đăng nhập: $e',
            onRetry: () => ref.invalidate(authStateProvider),
          ),
          data: (user) {
            if (user == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                context.go('/login');
              });
              return const LoadingView(text: 'Đang chuyển trang...');
            }

            final roleAsync = ref.watch(userRoleProvider);

            return roleAsync.when(
              loading: () => const LoadingView(text: 'Đang tải quyền tài khoản...'),
              error: (e, _) => _ErrorView(
                message: 'Không đọc được role: $e',
                onRetry: () => ref.invalidate(userRoleProvider),
              ),
              data: (role) {
                final r = (role ?? 'member').toLowerCase();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (r == 'admin') {
                    context.go('/admin/dashboard');
                  } else {
                    context.go('/member/home');
                  }
                });
                return const LoadingView(text: 'Đang vào ứng dụng...');
              },
            );
          },
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
