import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/package_model.dart';
import '../../models/registration_model.dart';
import '../../widgets/primary_button.dart';

class _MomoCreateResult {
  final String? payUrl;
  final String? deeplink;
  final String? orderId;
  const _MomoCreateResult({this.payUrl, this.deeplink, this.orderId});
}

class PackageDetailPage extends ConsumerWidget {
  final GymPackage pack;
  const PackageDetailPage({
    super.key,
    required this.pack,
  });

  /// Emulator: http://10.0.2.2:4000
  /// Máy thật: set --dart-define=MOMO_API_BASE_URL=https://<ngrok>.ngrok-free.app
  static const String momoApiBase = String.fromEnvironment(
    'MOMO_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000',
  );

  Future<_MomoCreateResult> _createMomo({
    required String paymentId,
    required String method, // 'wallet' | 'bank'
  }) async {
    final uri = Uri.parse('$momoApiBase/momo/create');

    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'paymentId': paymentId,
            'method': method,
          }),
        )
        .timeout(const Duration(seconds: 60));

    debugPrint('MoMo create => ${res.statusCode} ${res.body}');

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}

    final payUrl = data['payUrl']?.toString();
    final deeplink = data['deeplink']?.toString();
    final orderId = data['orderId']?.toString();

    if (res.statusCode < 200 || res.statusCode >= 300) {
      String? msg = data['message']?.toString();

      final momo = data['momo'];
      if (momo is Map) {
        final m = Map<String, dynamic>.from(momo);
        final momoMsg = (m['localMessage'] ?? m['message'])?.toString();
        final code = m['resultCode']?.toString();
        if (momoMsg != null && momoMsg.isNotEmpty) {
          msg = code != null ? 'MoMo[$code]: $momoMsg' : 'MoMo: $momoMsg';
        } else if (code != null) {
          msg = 'MoMo resultCode=$code';
        }
      }

      if (momoApiBase.contains('10.0.2.2')) {
        msg =
            '${msg ?? 'Gọi backend thất bại.'}\n\n'
            'Nếu bạn đang chạy trên MÁY THẬT: 10.0.2.2 sẽ không dùng được.\n'
            'Hãy set MOMO_API_BASE_URL = IP máy tính trong LAN hoặc ngrok https.';
      }

      throw Exception(msg ?? 'HTTP ${res.statusCode}: ${res.body}');
    }

    return _MomoCreateResult(payUrl: payUrl, deeplink: deeplink, orderId: orderId);
  }

  void _showLoading(BuildContext context, {String text = 'Đang xử lý...'}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true, // ✅ thống nhất với _hideLoading
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  void _hideLoading(BuildContext context) {
    final nav = Navigator.of(context, rootNavigator: true);
    if (nav.canPop()) nav.pop();
  }

  /// ✅ Xoá các payment pending của user (để khỏi kẹt hasPendingPayment)
  Future<int> _deleteUserPendingPayments(String userId) async {
    final ref = FirebaseDatabase.instance.ref('payments');
    final snap = await ref.get();
    if (!snap.exists || snap.value == null) return 0;

    final map = Map<String, dynamic>.from(snap.value as Map);
    int count = 0;

    for (final entry in map.entries) {
      final id = entry.key;
      final raw = entry.value;
      if (raw is! Map) continue;

      final p = Map<String, dynamic>.from(raw as Map);
      if (p['userId'] == userId && p['status'] == 'pending') {
        await ref.child(id).remove();
        count++;
      }
    }
    return count;
  }

  Future<void> _rollbackPayment(String paymentId) async {
    await FirebaseDatabase.instance.ref('payments/$paymentId').remove();
  }

  Future<void> _openPayLink({
    required String paymentId,
    required _MomoCreateResult result,
    required String method, // wallet | bank
  }) async {
    if (method == 'wallet') {
      final dl = result.deeplink;
      if (dl != null && dl.isNotEmpty) {
        final ok = await launchUrl(
          Uri.parse(dl),
          mode: LaunchMode.externalNonBrowserApplication,
        );
        if (ok) return;
      }
    }

    final pu = result.payUrl;
    if (pu != null && pu.isNotEmpty) {
      final ok = await launchUrl(
        Uri.parse(pu),
        mode: LaunchMode.externalApplication,
      );
      if (ok) return;
    }

    final payPageUrl = '$momoApiBase/momo/pay/$paymentId';
    final ok = await launchUrl(
      Uri.parse(payPageUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) {
      throw Exception('Không mở được link thanh toán.');
    }
  }

  Future<String?> _pickPayMethod(BuildContext context) async {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chọn cách thanh toán MoMo (TEST)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.phone_iphone),
                title: const Text('Mở MoMo(Ví MoMo)'),
                subtitle: const Text('captureWallet (deeplink)'),
                onTap: () => Navigator.of(sheetContext).pop('wallet'), // ✅
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết gói tập')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pack.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text('💰 Giá: ${Fmt.money(pack.price)}'),
                Text('⏳ Thời hạn: ${pack.duration} ngày'),
                const Spacer(),
                if (uid == null)
                  const Text('Vui lòng đăng nhập')
                else
                  StreamBuilder<Registration?>(
                    stream: ref
                        .read(registrationRepoProvider)
                        .streamActiveRegistration(uid),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final activeReg = snap.data;

                      if (activeReg != null) {
                        final remainDays =
                            activeReg.endAt.difference(DateTime.now()).inDays;

                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle,
                                  color: Colors.green),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Bạn đang sử dụng gói tập.\n'
                                  'Còn $remainDays ngày.',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return SizedBox(
                        width: double.infinity,
                        child: Column(
                          children: [
                            // ==========================
                            // 1) THANH TOÁN MOMO (TEST)
                            // ==========================
                            PrimaryButton(
                              text: 'Thanh toán MoMo (TEST)',
                              icon: Icons.account_balance_wallet,
                              onPressed: () async {
                                final paymentRepo =
                                    ref.read(paymentRepoProvider);

                                final hasPending =
                                    await paymentRepo.hasPendingPayment(uid);
                                if (hasPending) {
                                  if (!context.mounted) return;

                                  final retry = await showDialog<bool>(
                                    context: context,
                                    useRootNavigator: true,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('⏳ Đang có đơn pending'),
                                      content: const Text(
                                        'Bạn đang có 1 yêu cầu thanh toán đang chờ.\n'
                                        'Bạn muốn xoá đơn pending đó để tạo đơn MoMo mới không?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.of(dialogContext).pop(false),
                                          child: const Text('Huỷ'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () => Navigator.of(dialogContext).pop(true),
                                          child: const Text('Xoá & tạo lại'),
                                        ),
                                      ],
                                    ),
                                  );

                                  if (retry != true) return;

                                  _showLoading(context,
                                      text: 'Đang xoá đơn pending...');
                                  try {
                                    final deleted =
                                        await _deleteUserPendingPayments(uid);
                                    _hideLoading(context);

                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '✅ Đã xoá $deleted đơn pending. Bạn bấm thanh toán lại.',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    _hideLoading(context);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('❌ Xoá pending thất bại: $e'),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                final method = await _pickPayMethod(context);
                                if (method == null) return;

                                String? paymentId;

                                _showLoading(context, text: 'Đang tạo đơn MoMo...');
                                try {
                                  paymentId = await paymentRepo.createPayment(
                                    userId: uid,
                                    packageId: pack.id,
                                    packageName: pack.name,
                                    amount: pack.price,
                                    method: 'momo',
                                  );

                                  final result = await _createMomo(
                                    paymentId: paymentId,
                                    method: method,
                                  );

                                  await paymentRepo.attachMomoInfo(
                                    paymentId: paymentId,
                                    orderId: result.orderId,
                                    payUrl: result.payUrl,
                                  );

                                  _hideLoading(context);

                                  await _openPayLink(
                                    paymentId: paymentId,
                                    result: result,
                                    method: method,
                                  );

                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        '✅ Đã mở thanh toán MoMo.\n'
                                        'Nếu bạn thanh toán xong, hệ thống sẽ tự cập nhật khi IPN chạy (ngrok https).',
                                      ),
                                    ),
                                  );
                                } catch (e) {
                                  try {
                                    if (paymentId != null) {
                                      await _rollbackPayment(paymentId);
                                    }
                                  } catch (_) {}

                                  _hideLoading(context);
                                  if (!context.mounted) return;

                                  showDialog(
                                    context: context,
                                    useRootNavigator: true,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('❌ Lỗi MoMo (TEST)'),
                                      content: Text(e.toString()),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.of(dialogContext).pop(),
                                          child: const Text('OK'),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                              },
                            ),

                            const SizedBox(height: 10),

                            // ==========================
                            // 2) TIỀN MẶT TẠI QUẦY (ADMIN DUYỆT)
                            // ==========================
                            PrimaryButton(
                              text: 'Thanh toán tại quầy (tiền mặt)',
                              icon: Icons.payments_rounded,
                              onPressed: () async {
                                final paymentRepo = ref.read(paymentRepoProvider);

                                final hasPending =
                                    await paymentRepo.hasPendingPayment(uid);

                                if (hasPending) {
                                  if (!context.mounted) return;
                                  showDialog(
                                    context: context,
                                    useRootNavigator: true,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('⏳ Đang chờ xác nhận'),
                                      content: const Text(
                                        'Bạn đã có một yêu cầu thanh toán đang chờ.\n'
                                        'Vui lòng đợi admin xác nhận.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.of(dialogContext).pop(),
                                          child: const Text('Đã hiểu'),
                                        ),
                                      ],
                                    ),
                                  );
                                  return;
                                }

                                final ok = await showDialog<bool>(
                                  context: context,
                                  useRootNavigator: true,
                                  builder: (dialogContext) => AlertDialog(
                                    title: const Text('Thanh toán tại quầy'),
                                    content: const Text(
                                      'Bạn sẽ thanh toán trực tiếp tại quầy.\n'
                                      'Admin sẽ xác nhận để kích hoạt gói tập.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.of(dialogContext).pop(false),
                                        child: const Text('Huỷ'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () => Navigator.of(dialogContext).pop(true),
                                        child: const Text('Tạo yêu cầu'),
                                      ),
                                    ],
                                  ),
                                );

                                if (ok != true) return;

                                await paymentRepo.createPayment(
                                  userId: uid,
                                  packageId: pack.id,
                                  packageName: pack.name,
                                  amount: pack.price,
                                  method: 'cash',
                                );

                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      '✅ Đã tạo yêu cầu thanh toán tiền mặt.\n'
                                      'Vui lòng đến quầy để thanh toán, admin sẽ xác nhận.',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
