import 'package:firebase_database/firebase_database.dart';
import '../models/checkin_model.dart';

class CheckinRepo {
  final DatabaseReference db;
  CheckinRepo(this.db);

  // ================= ADMIN =================

  /// Admin check-in cho user trong 1 ca
  Future<void> checkin({
    required String scheduleId,
    required String userId,
    required String adminId,
  }) async {
    final ref = db.child('checkins/$scheduleId/$userId');

    // ❌ Không cho check-in trùng
    if ((await ref.get()).exists) return;

    await ref.set({
      'at': ServerValue.timestamp,
      'byAdminId': adminId,
    });
  }

  /// Kiểm tra user đã check-in ca này chưa
  Future<bool> isCheckedIn({
    required String scheduleId,
    required String userId,
  }) async {
    final snap =
        await db.child('checkins/$scheduleId/$userId').get();
    return snap.exists;
  }

  // ================= USER =================

  /// Lịch sử check-in của user
  Stream<List<Checkin>> streamUserCheckins(String userId) {
    return db.child('checkins').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <Checkin>[];

      final map = Map<String, dynamic>.from(data as Map);
      final items = <Checkin>[];

      for (final scheduleEntry in map.entries) {
        final users = scheduleEntry.value as Map?;
        if (users == null) continue;

        if (users.containsKey(userId)) {
          final c = Map<String, dynamic>.from(users[userId]);
          items.add(
            Checkin.fromRealtime(
              scheduleEntry.key,
              userId,
              c,
            ),
          );
        }
      }

      items.sort((a, b) => b.at.compareTo(a.at));
      return items;
    });
  }

  // ================= KPI =================

  /// Số lượt check-in hôm nay
  Stream<int> streamTodayCheckinsCount() {
    final start = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    ).millisecondsSinceEpoch;

    return db.child('checkins').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return 0;

      int count = 0;
      final map = Map<String, dynamic>.from(data as Map);

      for (final users in map.values) {
        final m = Map<String, dynamic>.from(users);
        for (final c in m.values) {
          if ((c['at'] ?? 0) >= start) count++;
        }
      }
      return count;
    });
  }
}
