import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/providers/auth_providers.dart';
import '../../core/utils/formatters.dart';

import '../../models/user_model.dart';
import '../../models/payment_model.dart';
import '../../models/package_model.dart';

import '../../widgets/primary_button.dart';
import '../../widgets/loading_view.dart';

class MemberProfilePage extends ConsumerStatefulWidget {
  const MemberProfilePage({super.key});

  @override
  ConsumerState<MemberProfilePage> createState() => _MemberProfilePageState();
}

class _MemberProfilePageState extends ConsumerState<MemberProfilePage>
    with WidgetsBindingObserver {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  bool _saving = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Khi user thanh toán xong trên browser rồi quay lại app -> rebuild để UI update ngay
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  Future<void> _save(String uid) async {
    setState(() => _saving = true);
    try {
      await ref.read(userRepoProvider).updateUser(
            uid,
            name: _name.text.trim(),
            phone: _phone.text.trim(),
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Chưa đăng nhập')),
      );
    }

    final usersStream = ref.watch(userRepoProvider).streamUsers();
    final packagesStream =
        ref.watch(packageRepoProvider).streamPackages(onlyActive: false);
    final paymentsStream =
        ref.watch(paymentRepoProvider).streamUserPayments(uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tài khoản'),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () => ref.read(authServiceProvider).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder<List<GymPackage>>(
        stream: packagesStream,
        builder: (context, pkgSnap) {
          final packages = pkgSnap.data ?? const <GymPackage>[];
          final Map<String, GymPackage> packageMap = {
            for (final p in packages) p.id: p,
          };

          return StreamBuilder<List<AppUser>>(
            stream: usersStream,
            builder: (context, userSnap) {
              if (userSnap.connectionState == ConnectionState.waiting) {
                return const LoadingView();
              }

              final users = userSnap.data ?? [];
              final me = users.firstWhere(
                (u) => u.id == uid,
                orElse: () => AppUser(
                  id: uid,
                  name: '',
                  phone: '',
                  role: 'member',
                  tier: 'none',
                  createdAt: DateTime.now(),
                ),
              );

              // Gán dữ liệu 1 lần duy nhất
              if (!_initialized) {
                _name.text = me.name;
                _phone.text = me.phone;
                _initialized = true;
              }

              return Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        children: [
                          /// ===== THÔNG TIN CÁ NHÂN =====
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _name,
                                    decoration: const InputDecoration(
                                      labelText: 'Họ tên',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Số điện thoại',
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    width: double.infinity,
                                    child: PrimaryButton(
                                      text: 'Lưu thay đổi',
                                      icon: Icons.save_outlined,
                                      loading: _saving,
                                      onPressed: () => _save(uid),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          /// ===== HẠNG HỘI VIÊN =====
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.verified_user),
                              title: const Text('Hạng hội viên'),
                              subtitle: Text(_tierText(me.tier)),
                              trailing: _tierBadge(me.tier),
                            ),
                          ),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.support_agent),
                              title: const Text('Chat hỗ trợ'),
                              subtitle: const Text('Hỏi về gói tập, thanh toán, check-in...'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/member/chat'),
                            ),
                          ),

                          const SizedBox(height: 12),

                          /// ===== THÔNG TIN =====
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.info_outline),
                              title: const Text('Thông tin'),
                              subtitle: Text(
                                'Email: ${FirebaseAuth.instance.currentUser?.email ?? ''}\nUID: $uid',
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          /// ===== LỊCH SỬ THANH TOÁN (HIỂN THỊ TÊN GÓI) =====
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'Lịch sử thanh toán',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            context.push('/member/payments'),
                                        child: const Text('Xem tất cả'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  StreamBuilder<List<Payment>>(
                                    stream: paymentsStream,
                                    builder: (context, paySnap) {
                                      if (!paySnap.hasData) {
                                        return const LoadingView();
                                      }

                                      final items = paySnap.data!;
                                      if (items.isEmpty) {
                                        return const Text(
                                          'Chưa có giao dịch nào',
                                          style: TextStyle(color: Colors.grey),
                                        );
                                      }

                                      // chỉ show 3 giao dịch gần nhất cho gọn
                                      final showItems =
                                          items.take(3).toList(growable: false);

                                      return Column(
                                        children: showItems.map((p) {
                                          final packName =
                                              packageMap[p.packageId]?.name ??
                                                  'Gói: ${p.packageId}';

                                          return Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 10),
                                            child: Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade100,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                    _statusIcon(p.status),
                                                    color:
                                                        _statusColor(p.status),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Expanded(
                                                              child: Text(
                                                                '💰 ${Fmt.money(p.amount)}',
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                              ),
                                                            ),
                                                            _statusChip(p.status),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                            height: 4),
                                                        Text('📦 $packName'),
                                                        Text(
                                                            '🕒 Tạo: ${Fmt.dt(p.createdAt)}'),
                                                        if (p.confirmedAt !=
                                                            null)
                                                          Text(
                                                            '✔ Xác nhận: ${Fmt.dt(p.confirmedAt!)}',
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// ===== TEXT HẠNG =====
  String _tierText(String tier) {
    switch (tier) {
      case 'diamond':
        return 'Kim cương';
      case 'platinum':
        return 'Bạch kim';
      case 'gold':
        return 'Vàng';
      default:
        return 'Chưa có gói';
    }
  }

  /// ===== BADGE =====
  Widget _tierBadge(String tier) {
    switch (tier) {
      case 'diamond':
        return _buildBadge(Icons.diamond, Colors.blueGrey);
      case 'platinum':
        return _buildBadge(Icons.workspace_premium, Colors.grey);
      case 'gold':
        return _buildBadge(Icons.star, Colors.amber);
      default:
        return _buildBadge(Icons.block, Colors.redAccent);
    }
  }

  /// ===== PAYMENT UI HELPERS =====
  Color _statusColor(String status) {
    switch (status) {
      case 'paid':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'paid':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      default:
        return Icons.hourglass_top;
    }
  }

  Widget _statusChip(String status) {
    final text = switch (status) {
      'paid' => 'Đã thanh toán',
      'rejected' => 'Bị từ chối',
      _ => 'Đang chờ',
    };

    final bg = switch (status) {
      'paid' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bg.withOpacity(0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: bg,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildBadge(IconData icon, Color color) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: color,
      child: Icon(icon, size: 18, color: Colors.white),
    );
  }
}
