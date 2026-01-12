import 'package:firebase_database/firebase_database.dart';
import '../models/notification_model.dart';

class NotificationRepo {
  final DatabaseReference db;
  NotificationRepo(this.db);

  /// ================= STREAM THEO ROLE =================
  Stream<List<AppNotification>> streamNotificationsForRole(
      String role) {
    return db.child('notifications').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <AppNotification>[];

      final raw = Map<String, dynamic>.from(
        (data as Map).cast<String, dynamic>(),
      );

      final items = raw.entries
          .map((e) =>
              AppNotification.fromRealtime(e.key, e.value))
          .where(
            (n) => n.toRole == 'all' || n.toRole == role,
          )
          .toList();

      items.sort((a, b) =>
          b.createdAt.compareTo(a.createdAt));
      return items;
    });
  }

  /// ================= ADMIN TẠO THÔNG BÁO =================
  Future<void> createNotification({
    required String title,
    required String body,
    String toRole = 'all', // 👈 MẶC ĐỊNH GỬI CHO TẤT CẢ
  }) async {
    await db.child('notifications').push().set({
      'title': title,
      'body': body,
      'toRole': toRole,
      'createdAt': ServerValue.timestamp,
    });
  }
}
