import 'package:firebase_database/firebase_database.dart';
import '../models/schedule_model.dart';

class ScheduleRepo {
  final DatabaseReference db;
  ScheduleRepo(this.db);

  // ================= ADMIN =================

  /// Stream toàn bộ lịch (Admin)
  Stream<List<ScheduleItem>> streamAllSchedules() {
    return db.child('schedules').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <ScheduleItem>[];

      final map = Map<String, dynamic>.from(data as Map);

      final items = map.entries
          .map((e) => ScheduleItem.fromRealtime(e.key, e.value))
          .toList();

      items.sort((a, b) => b.startAt.compareTo(a.startAt));
      return items;
    });
  }

  /// KPI: số ca tập hôm nay
  Stream<int> streamTodaySchedulesCount() {
    final now = DateTime.now();
    final startDay = DateTime(now.year, now.month, now.day);
    final endDay = startDay.add(const Duration(days: 1));

    return db.child('schedules').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return 0;

      final map = Map<String, dynamic>.from(data as Map);

      return map.values.where((e) {
        final startAt =
            DateTime.fromMillisecondsSinceEpoch(e['startAt']);
        return !startAt.isBefore(startDay) &&
            startAt.isBefore(endDay);
      }).length;
    });
  }

  /// KPI: số ca đã full
  Stream<int> streamFullSchedulesCount() {
    return db.child('schedules').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return 0;

      final map = Map<String, dynamic>.from(data as Map);

      return map.values.where((e) {
        final capacity = e['capacity'] ?? 0;
        return capacity <= 0;
      }).length;
    });
  }

  /// Admin tạo ca theo slot cố định
  Future<void> createScheduleBySlot({
  required String trainerName,
  required String trainerImageUrl,
  required DateTime date,
  required String slot, // morning | afternoon | evening
  required int capacity,
  required String note,
}) async {
  late DateTime startAt;
  late DateTime endAt;

  if (slot == 'morning') {
    startAt = DateTime(date.year, date.month, date.day, 6, 0);
    endAt = DateTime(date.year, date.month, date.day, 8, 0);
  } else if (slot == 'afternoon') {
    startAt = DateTime(date.year, date.month, date.day, 16, 0);
    endAt = DateTime(date.year, date.month, date.day, 18, 0);
  } else {
    startAt = DateTime(date.year, date.month, date.day, 18, 30);
    endAt = DateTime(date.year, date.month, date.day, 20, 30);
  }

  await db.child('schedules').push().set({
    'trainerName': trainerName,
    'trainerImageUrl': trainerImageUrl,
    'startAt': startAt.millisecondsSinceEpoch,
    'endAt': endAt.millisecondsSinceEpoch,
    'capacity': capacity,
    'slot': slot,
    'note': note,
  });


}

  /// Xoá lịch
  Future<void> deleteSchedule(String id) async {
    await db.child('schedules/$id').remove();
    await db.child('schedule_registrations/$id').remove();
  }

  // ================= USER =================

  /// User xem các ca còn chỗ để đăng ký
  Stream<List<ScheduleItem>> streamAvailableSchedules() {
    return db.child('schedules').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <ScheduleItem>[];

      final map = Map<String, dynamic>.from(data as Map);

      final items = map.entries
          .map((e) => ScheduleItem.fromRealtime(e.key, e.value))
          .where((s) => s.capacity > 0)
          .toList();

      items.sort((a, b) => a.startAt.compareTo(b.startAt));
      return items;
    });
  }

  /// ================== CHECK ĐÃ ĐĂNG KÝ CHƯA ==================
  Future<bool> isRegistered({
    required String scheduleId,
    required String userId,
  }) async {
    final ref =
        db.child('schedule_registrations/$scheduleId/$userId');
    final snap = await ref.get();
    return snap.exists;
  }
/// ===== ADMIN: LẤY DS USER ID ĐÃ ĐĂNG KÝ 1 CA =====
  Future<List<String>> getRegisteredUserIds(String scheduleId) async {
    final ref = db.child('schedule_registrations/$scheduleId');
    final snap = await ref.get();

    if (!snap.exists) return [];

    final map = Map<String, dynamic>.from(snap.value as Map);
    return map.keys.toList(); // 👈 danh sách userId
  }

  /// ================== ĐĂNG KÝ CA ==================
  Future<void> registerSchedule({
    required String scheduleId,
    required String userId,
  }) async {
    final regRef =
        db.child('schedule_registrations/$scheduleId/$userId');

    // ❌ Chặn đăng ký trùng
    if ((await regRef.get()).exists) return;

    // ✅ Trừ slot bằng transaction (AN TOÀN)
    await db.child('schedules/$scheduleId/capacity')
        .runTransaction((value) {
      final current = (value as int?) ?? 0;
      if (current <= 0) return Transaction.abort();
      return Transaction.success(current - 1);
    });

    // ✅ Lưu đăng ký
    await regRef.set(true);
  }

  /// ================== HỦY ĐĂNG KÝ ==================
  Future<void> cancelRegistration({
    required String scheduleId,
    required String userId,
  }) async {
    final regRef =
        db.child('schedule_registrations/$scheduleId/$userId');

    if (!(await regRef.get()).exists) return;

    // ❌ Xoá đăng ký
    await regRef.remove();

    // ✅ Trả lại slot
    await db.child('schedules/$scheduleId/capacity')
        .runTransaction((value) {
      final current = (value as int?) ?? 0;
      return Transaction.success(current + 1);
    });
  }
}
