import 'package:firebase_database/firebase_database.dart';
import '../models/user_model.dart';

class UserRepo {
  final DatabaseReference db;
  UserRepo(this.db);

  /// Stream danh sách user (sort mới nhất trước)
  Stream<List<AppUser>> streamUsers() {
    final ref = db.child('users');

    return ref.onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <AppUser>[];

      final map = Map<String, dynamic>.from(data as Map);

      final items = map.entries.map((e) {
        final v = e.value;
        final m = (v is Map)
            ? Map<String, dynamic>.from(v)
            : <String, dynamic>{};
        return AppUser.fromRealtime(e.key, m);
      }).toList();

      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    });
  }

  /// Stream user theo uid
  Stream<AppUser?> streamUser(String uid) {
    final ref = db.child('users/$uid');
    return ref.onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return null;

      final m = (data is Map)
          ? Map<String, dynamic>.from(data)
          : <String, dynamic>{};

      return AppUser.fromRealtime(uid, m);
    });
  }

  /// Lấy role của user (fallback member)
  Future<String> getRole(String uid) async {
    try {
      final snap = await db.child('users/$uid/role').get();
      if (snap.exists && snap.value != null) return snap.value.toString();
      return 'member';
    } catch (_) {
      return 'member';
    }
  }

  /// Cập nhật thông tin user
  Future<void> updateUser(
    String uid, {
    required String name,
    required String phone,
  }) async {
    await db.child('users/$uid').update({
      'name': name,
      'phone': phone,
    });
  }

  /// ✅ NEW: đảm bảo node user tồn tại (khỏi null)
  /// gọi sau khi login/register là đẹp nhất
  Future<void> ensureUserExists(
    String uid, {
    String name = '',
    String phone = '',
  }) async {
    final ref = db.child('users/$uid');
    final snap = await ref.get();

    if (snap.exists && snap.value != null) return;

    await ref.set({
      'name': name,
      'phone': phone,
      'role': 'member',
      'tier': 'none',
      'createdAt': ServerValue.timestamp,
    });
  }

  /// ✅ FIX: getUserById - luôn trả AppUser (không null)
  /// Nếu chưa có node /users/$uid thì trả user mặc định
  Future<AppUser> getUserById(String uid) async {
    final snap = await db.child('users/$uid').get();

    if (!snap.exists || snap.value == null) {
      return AppUser(
        id: uid,
        name: '',
        phone: '',
        role: 'member',
        tier: 'none',
        createdAt: DateTime.now(),
      );
    }

    final m = (snap.value is Map)
        ? Map<String, dynamic>.from(snap.value as Map)
        : <String, dynamic>{};

    return AppUser.fromRealtime(uid, m);
  }

  /// Set role (admin / member)
  Future<void> setRole(String uid, String role) async {
    await db.child('users/$uid').update({'role': role});
  }
}
