import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_manager_app/models/user_model.dart';

import '../../core/providers/repos_providers.dart';
import '../../core/utils/formatters.dart';
import '../../models/schedule_model.dart';
import '../../models/trainer_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_view.dart';

class SchedulesManagePage extends ConsumerWidget {
  const SchedulesManagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream =
        ref.watch(scheduleRepoProvider).streamAllSchedules();

    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý lịch tập')),
      body: StreamBuilder<List<ScheduleItem>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final items = snap.data ?? [];
          if (items.isEmpty) {
            return const EmptyState(
              title: 'Chưa có lịch tập',
              subtitle: 'Bấm + để tạo ca tập',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final s = items[i];

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: s.trainerImageUrl.isNotEmpty
                        ? NetworkImage(s.trainerImageUrl)
                        : null,
                    child: s.trainerImageUrl.isEmpty
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(
                    '${Fmt.date(s.startAt)} • ${_slotLabel(s.slot)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'HLV: ${s.trainerName}\n'
                    'Còn ${s.capacity} chỗ\n'
                    '${s.note}',
                  ),
                  isThreeLine: true,
                  onTap: () =>
                      _openRegisteredUsers(context, ref, s.id),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.red),
                    onPressed: () => ref
                        .read(scheduleRepoProvider)
                        .deleteSchedule(s.id),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreator(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  // ================= CREATE =================
  Future<void> _openCreator(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final capacityCtrl = TextEditingController(text: '10');
    final noteCtrl = TextEditingController();

    DateTime date = DateTime.now();
    String slot = 'morning';
    Trainer? selectedTrainer;

    // ✅ CHỈ LẤY HLV ACTIVE
    final trainers = await ref
        .read(trainerRepoProvider)
        .streamTrainers(onlyActive: true)
        .first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Tạo ca tập'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                DropdownButtonFormField<Trainer>(
                  value: selectedTrainer,
                  decoration: const InputDecoration(
                    labelText: 'Huấn luyện viên',
                  ),
                  items: trainers.map((t) {
                    return DropdownMenuItem(
                      value: t,
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundImage: t.imageUrl.isNotEmpty
                                ? NetworkImage(t.imageUrl)
                                : null,
                            child: t.imageUrl.isEmpty
                                ? const Icon(Icons.person, size: 14)
                                : null,
                          ),
                          const SizedBox(width: 8),
                          Text(t.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (v) =>
                      setState(() => selectedTrainer = v),
                ),

                const SizedBox(height: 10),

                DropdownButtonFormField<String>(
                  value: slot,
                  decoration:
                      const InputDecoration(labelText: 'Ca tập'),
                  items: const [
                    DropdownMenuItem(
                        value: 'morning',
                        child: Text('🌅 Sáng (06–08)')),
                    DropdownMenuItem(
                        value: 'afternoon',
                        child: Text('🌤 Chiều (16–18)')),
                    DropdownMenuItem(
                        value: 'evening',
                        child: Text('🌙 Tối (18:30–20:30)')),
                  ],
                  onChanged: (v) =>
                      setState(() => slot = v!),
                ),

                const SizedBox(height: 10),
                TextField(
                  controller: capacityCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Số chỗ'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Ghi chú'),
                ),

                const SizedBox(height: 10),
                ListTile(
                  title: Text('Ngày: ${Fmt.date(date)}'),
                  trailing:
                      const Icon(Icons.calendar_today),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2035),
                      initialDate: date,
                    );
                    if (d != null) setState(() => date = d);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: selectedTrainer == null
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Tạo'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || selectedTrainer == null) return;

    await ref.read(scheduleRepoProvider).createScheduleBySlot(
      trainerName: selectedTrainer!.name,
      trainerImageUrl: selectedTrainer!.imageUrl,
      date: date,
      slot: slot,
      capacity: int.tryParse(capacityCtrl.text) ?? 0,
      note: noteCtrl.text.trim(),
);

  }

  // ================= DS ĐĂNG KÝ =================
  void _openRegisteredUsers(
  BuildContext context,
  WidgetRef ref,
  String scheduleId,
) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => Padding(
      padding: const EdgeInsets.all(16),
      child: FutureBuilder<List<String>>(
        future: ref
            .read(scheduleRepoProvider)
            .getRegisteredUserIds(scheduleId),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }

          final userIds = snap.data ?? [];
          if (userIds.isEmpty) {
            return const EmptyState(
              title: 'Chưa có ai đăng ký',
            );
          }

          return ListView.separated(
            itemCount: userIds.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, i) {
              final uid = userIds[i];

              /// 🔥 LOAD USER + CHECK-IN STATE
              return FutureBuilder(
                future: Future.wait([
                  ref.read(userRepoProvider).getUserById(uid),
                  ref.read(checkinRepoProvider).isCheckedIn(
                        scheduleId: scheduleId,
                        userId: uid,
                      ),
                ]),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const ListTile(
                      leading: CircleAvatar(
                        child: Icon(Icons.person),
                      ),
                      title: Text('Đang tải...'),
                    );
                  }

                  final user = snap.data![0] as AppUser;
                  final isCheckedIn = snap.data![1] as bool;

                  return ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        user.name.isNotEmpty
                            ? user.name[0].toUpperCase()
                            : '?',
                      ),
                    ),

                    title: Text(
                      user.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    subtitle: Text(
                      'SĐT: ${user.phone.isNotEmpty ? user.phone : 'Chưa cập nhật'}',
                    ),

                    /// ✅ CHECK-IN BUTTON
                    trailing: isCheckedIn
                        ? const Chip(
                            label: Text('Đã check-in'),
                            backgroundColor: Colors.green,
                          )
                        : IconButton(
                            icon: const Icon(
                              Icons.check_circle,
                              color: Colors.blue,
                            ),
                            tooltip: 'Check-in hội viên',
                            onPressed: () async {
                              final adminId =
                                  FirebaseAuth.instance.currentUser!.uid;

                              await ref
                                  .read(checkinRepoProvider)
                                  .checkin(
                                    scheduleId: scheduleId,
                                    userId: uid,
                                    adminId: adminId,
                                  );

                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '✅ Đã check-in cho ${user.name}',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                  );
                },
              );
            },
          );
        },
      ),
    ),
  );
}



  String _slotLabel(String slot) {
    switch (slot) {
      case 'morning':
        return 'Sáng';
      case 'afternoon':
        return 'Chiều';
      default:
        return 'Tối';
    }
  }
}
