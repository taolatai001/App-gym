import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'app_keys.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const ProviderScope(child: GymApp()));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    DeepLinkHandler.instance.start();
  });
}

class DeepLinkHandler {
  DeepLinkHandler._();
  static final instance = DeepLinkHandler._();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  void start() async {
    final init = await _appLinks.getInitialLink();
    if (init != null) _handle(init);

    _sub ??= _appLinks.uriLinkStream.listen(_handle, onError: (_) {});
  }

  Future<void> _handle(Uri uri) async {
    // backend return đang mở: gymmanager://payment-return?paymentId=...
    if (uri.scheme != 'gymmanager') return;
    if (uri.host != 'payment-return') return;

    final paymentId = uri.queryParameters['paymentId'];
    if (paymentId == null || paymentId.isEmpty) return;

    // ✅ chỉ cần quay lại app là xong
    _showSnack('Đã quay lại app');
  }

  void _showSnack(String msg) {
    final ms = rootMessengerKey.currentState;
    if (ms == null) return;
    ms.clearSnackBars();
    ms.showSnackBar(SnackBar(content: Text(msg)));
  }

  void dispose() => _sub?.cancel();
}
