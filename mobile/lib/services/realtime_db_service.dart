import 'package:firebase_database/firebase_database.dart';

class RealtimeDbService {
  final DatabaseReference db;
  RealtimeDbService(this.db);

  /// Lấy reference tới 1 node
  DatabaseReference ref(String path) => db.child(path);

  /// Stream toàn bộ node
  Stream<DatabaseEvent> stream(String path) {
    return db.child(path).onValue;
  }

  /// Lấy snapshot 1 lần
  Future<DataSnapshot> getOnce(String path) {
    return db.child(path).get();
  }

  /// Set dữ liệu (ghi đè)
  Future<void> set(String path, Map<String, dynamic> data) {
    return db.child(path).set(data);
  }

  /// Update dữ liệu (merge)
  Future<void> update(String path, Map<String, dynamic> data) {
    return db.child(path).update(data);
  }

  /// Add node mới (push)
  Future<void> push(String path, Map<String, dynamic> data) {
    return db.child(path).push().set(data);
  }

  /// Delete node
  Future<void> remove(String path) {
    return db.child(path).remove();
  }
}
