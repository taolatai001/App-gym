import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/schedule_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class MemberSchedulePage extends ConsumerWidget {
  const MemberSchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream =
        ref.watch(scheduleRepoProvider).streamAvailableSchedules();

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch tập')),
      body: StreamBuilder<List<ScheduleItem>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const EmptyState(
              title: 'Chưa có ca tập',
              subtitle: 'Vui lòng quay lại sau',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final s = items[i];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 22,
                    backgroundImage: s.trainerImageUrl.isNotEmpty
                        ? NetworkImage(s.trainerImageUrl)
                        : null,
                    child: s.trainerImageUrl.isEmpty
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(
                    '${Fmt.date(s.startAt)} • ${_slotText(s.slot)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'HLV: ${s.trainerName}\n'
                    'Còn ${s.capacity} chỗ',
                  ),
                  trailing:
                      const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () =>
                      _openScheduleDetail(context, ref, s),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ================== CHI TIẾT BUỔI TẬP ==================
  void _openScheduleDetail(
    BuildContext context,
    WidgetRef ref,
    ScheduleItem s,
  ) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FutureBuilder<bool>(
        future: ref.read(scheduleRepoProvider).isRegistered(
              scheduleId: s.id,
              userId: uid,
            ),
        builder: (context, snap) {
          final isRegistered = snap.data ?? false;

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chi tiết buổi tập',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),

                _infoRow(Icons.calendar_today,
                    'Ngày: ${Fmt.date(s.startAt)}'),
                _infoRow(Icons.access_time,
                    'Ca: ${_slotText(s.slot)}'),
                _infoRow(Icons.person,
                    'Huấn luyện viên: ${s.trainerName}'),
                _infoRow(Icons.groups,
                    'Còn ${s.capacity} chỗ trống'),

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: isRegistered
                      // ===== HỦY =====
                      ? OutlinedButton.icon(
                          icon: const Icon(Icons.cancel),
                          label: const Text('Hủy đăng ký'),
                          onPressed: () async {
                            await ref
                                .read(scheduleRepoProvider)
                                .cancelRegistration(
                                  scheduleId: s.id,
                                  userId: uid,
                                );

                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('❌ Đã hủy đăng ký buổi tập'),
                                ),
                              );
                            }
                          },
                        )

                      // ===== ĐĂNG KÝ (CÓ RÀNG BUỘC GÓI) =====
                      : FilledButton.icon(
                          icon: const Icon(
                              Icons.check_circle_outline),
                          label:
                              const Text('Đăng ký buổi tập'),
                          onPressed: s.capacity > 0
                              ? () async {
                                  // ✅ CHỈ DÙNG ACTIVE REGISTRATION
                                  final active = await ref
                                      .read(
                                          registrationRepoProvider)
                                      .getActiveRegistration(uid);

                                  if (active == null) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            '❌ Bạn chưa có gói tập còn hạn'),
                                      ),
                                    );
                                    return;
                                  }

                                  await ref
                                      .read(
                                          scheduleRepoProvider)
                                      .registerSchedule(
                                        scheduleId: s.id,
                                        userId: uid,
                                      );

                                  if (context.mounted) {
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            '✅ Đăng ký buổi tập thành công'),
                                      ),
                                    );
                                  }
                                }
                              : null,
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  String _slotText(String slot) {
    switch (slot) {
      case 'morning':
        return '🌅 Sáng';
      case 'afternoon':
        return '🌤 Chiều';
      default:
        return '🌙 Tối';
    }
  }
}
