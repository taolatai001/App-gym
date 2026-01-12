import 'package:firebase_database/firebase_database.dart';

import '../models/registration_model.dart';
import '../models/package_model.dart';

class RegistrationRepo {
  final DatabaseReference db;
  RegistrationRepo(this.db);

  /// ================= STREAM LATEST (an toàn) =================
  Stream<Registration?> streamLatestRegistration(String uid) {
    return db.child('registrations').onValue.map((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) return null;

      final raw = Map<String, dynamic>.from(event.snapshot.value as Map);

      final regs = <Registration>[];

      for (final e in raw.entries) {
        if (e.value is! Map) continue;
        final data = Map<String, dynamic>.from(e.value as Map);

        if ((data['userId'] ?? '').toString() != uid) continue;

        regs.add(Registration.fromRealtime(e.key, data));
      }

      if (regs.isEmpty) return null;

      regs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return regs.first;
    });
  }

  /// ================= LẤY GÓI GẦN NHẤT =================
  Future<Registration?> getLatestRegistration(String userId) async {
    final snap = await db
        .child('registrations')
        .orderByChild('userId')
        .equalTo(userId)
        .get();

    if (!snap.exists || snap.value == null) return null;

    final map = Map<String, dynamic>.from(snap.value as Map);

    final regs = map.entries.map((e) {
      final data = e.value is Map ? Map<String, dynamic>.from(e.value as Map) : <String, dynamic>{};
      return Registration.fromRealtime(e.key, data);
    }).toList();

    regs.sort((a, b) => b.endAt.compareTo(a.endAt));
    return regs.first;
  }

  /// ================= GÓI ĐANG HIỆU LỰC (Future) =================
  Future<Registration?> getActiveRegistration(String uid) async {
    final snap = await db.child('registrations').get();
    if (!snap.exists || snap.value == null) return null;

    final map = Map<String, dynamic>.from(snap.value as Map);
    final now = DateTime.now();

    final active = <Registration>[];

    for (final e in map.entries) {
      if (e.value is! Map) continue;
      final data = Map<String, dynamic>.from(e.value as Map);

      if ((data['userId'] ?? '').toString() != uid) continue;

      final reg = Registration.fromRealtime(e.key, data);
      if (reg.endAt.isAfter(now)) active.add(reg);
    }

    if (active.isEmpty) return null;

    active.sort((a, b) => b.endAt.compareTo(a.endAt));
    return active.first;
  }

  /// ================= STREAM GÓI ĐANG HIỆU LỰC (dùng để auto refresh UI) =================
  Stream<Registration?> streamActiveRegistration(String uid) {
    return db
        .child('registrations')
        .orderByChild('userId')
        .equalTo(uid)
        .onValue
        .map((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) return null;

      final map = Map<String, dynamic>.from(event.snapshot.value as Map);
      final now = DateTime.now();

      Registration? best;

      for (final e in map.entries) {
        if (e.value is! Map) continue;
        final data = Map<String, dynamic>.from(e.value as Map);

        final reg = Registration.fromRealtime(e.key, data);
        if (!reg.endAt.isAfter(now)) continue;

        if (best == null || reg.endAt.isAfter(best.endAt)) best = reg;
      }

      return best;
    });
  }

  /// ================= USER THANH TOÁN (QR / MOCK) =================
  Future<void> mockPayAndRegister({
    required String uid,
    required GymPackage pack,
  }) async {
    await _createRegistration(uid, pack, paymentMethod: 'MOCK');
  }

  /// ================= CORE LOGIC =================
  Future<void> _createRegistration(
    String uid,
    GymPackage pack, {
    required String paymentMethod,
  }) async {
    final start = DateTime.now();
    final end = start.add(Duration(days: pack.duration));

    final regRef = db.child('registrations').push();
    await regRef.set({
      'userId': uid,
      'packageId': pack.id,
      'startAt': start.millisecondsSinceEpoch,
      'endAt': end.millisecondsSinceEpoch,
      'paid': true,
      'paymentMethod': paymentMethod,
      'createdAt': ServerValue.timestamp,
    });

    // UPDATE TIER
    final tier = _mapTierFromPackage(pack);
    await db.child('users/$uid').update({'tier': tier});
  }

  String _mapTierFromPackage(GymPackage pack) {
    if (pack.price >= 3000000) return 'diamond';
    if (pack.price >= 1500000) return 'platinum';
    return 'gold';
  }
}
