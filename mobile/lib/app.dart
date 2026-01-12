import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'app_keys.dart';

class GymApp extends ConsumerWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Gym Manager',
      theme: AppTheme.light(),
      routerConfig: router,

      // ✅ để show SnackBar khi nhận deeplink
      scaffoldMessengerKey: rootMessengerKey,
    );
  }
}
