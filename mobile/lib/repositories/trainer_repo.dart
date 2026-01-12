import 'package:firebase_database/firebase_database.dart';
import '../models/trainer_model.dart';

class TrainerRepo {
  final DatabaseReference db;
  TrainerRepo(this.db);

  Stream<List<Trainer>> streamTrainers({bool onlyActive = true}) {
    return db.child('trainers').onValue.map((event) {
      final data = event.snapshot.value;
      if (data == null) return <Trainer>[];

      final map = Map<String, dynamic>.from(data as Map);

      final items = map.entries
          .map((e) => Trainer.fromRealtime(e.key, e.value))
          .where((t) => !onlyActive || t.isActive)
          .toList();

      items.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return items;
    });
  }

  /// CREATE
  Future<void> createTrainer({
    required String name,
    required String imageUrl,
  }) async {
    await db.child('trainers').push().set({
      'name': name,
      'imageUrl': imageUrl,
      'isActive': true,
    });
  }

  /// UPDATE
  Future<void> updateTrainer(Trainer t) async {
    await db.child('trainers/${t.id}').update(t.toMap());
  }

  /// DELETE
  Future<void> deleteTrainer(String id) async {
    await db.child('trainers/$id').remove();
  }
}
