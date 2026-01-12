import 'package:firebase_database/firebase_database.dart';
import '../models/package_model.dart';

class PackageRepo {
  final DatabaseReference db;
  PackageRepo(this.db);

  /// ================= STREAM GÓI TẬP =================
  Stream<List<GymPackage>> streamPackages({bool onlyActive = true}) {
    final ref = db.child('packages');

    return ref.onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <GymPackage>[];

      final map = Map<String, dynamic>.from(data as Map);

      final items = map.entries
          .map((e) => GymPackage.fromRealtime(e.key, e.value))
          .where((p) => !onlyActive || p.isActive)
          .toList();

      // sort theo giá
      items.sort((a, b) => a.price.compareTo(b.price));
      return items;
    });
  }

  /// ================= GET PACKAGE BY ID (🔥 BẮT BUỘC CHO PAYMENT) =================
  Future<GymPackage?> getPackageById(String id) async {
    final snap = await db.child('packages/$id').get();

    if (!snap.exists || snap.value == null) return null;

    return GymPackage.fromRealtime(
      id,
      Map<String, dynamic>.from(snap.value as Map),
    );
  }

  /// ================= CREATE =================
  Future<void> createPackage(GymPackage p) async {
    final ref = db.child('packages').push();
    await ref.set(p.toMap());
  }

  /// ================= UPDATE =================
  Future<void> updatePackage(GymPackage p) async {
    await db.child('packages/${p.id}').update(p.toMap());
  }

  /// ================= SEED DEFAULT =================
  Future<void> seedDefaultPackages() async {
    final snap = await db.child('packages').get();
    if (snap.exists) return; // ❌ có rồi thì không seed

    await db.child('packages').push().set({
      'name': 'Gói Vàng',
      'price': 800000,
      'duration': 30,
      'isActive': true,
    });

    await db.child('packages').push().set({
      'name': 'Gói Bạch Kim',
      'price': 1800000,
      'duration': 90,
      'isActive': true,
    });

    await db.child('packages').push().set({
      'name': 'Gói Kim Cương',
      'price': 3500000,
      'duration': 180,
      'isActive': true,
    });
  }

  /// ================= DELETE =================
  Future<void> deletePackage(String id) async {
    await db.child('packages/$id').remove();
  }
}
