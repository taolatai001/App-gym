import 'package:firebase_database/firebase_database.dart';
import '../models/payment_model.dart';

class PaymentRepo {
  final DatabaseReference db;
  PaymentRepo(this.db);

  /// USER tạo payment (pending)
  /// trả về paymentId (push key)
  Future<String> createPayment({
    required String userId,
    required String packageId,
    required int amount,
    String? packageName,
    String method = 'cash', // momo | cash | manual | qr
  }) async {
    final ref = db.child('payments').push();

   await ref.set({
  'userId': userId,
  'packageId': packageId,
  'packageName': packageName,
  'amount': amount,
  'status': 'pending',
  'method': method,
  
  // giữ lại 2 field bạn đang dùng
  'orderId': null,
  'payUrl': null,

  // ✅ thêm để tương thích backend (không bắt buộc)
  'momoOrderId': null,
  'momoPayUrl': null,

  'createdAt': ServerValue.timestamp,
  'confirmedAt': null,
  'expiresAt': null,
});

    final key = ref.key;
    if (key == null || key.isEmpty) {
      throw Exception(
        'Không tạo được paymentId (ref.key=null). Kiểm tra Firebase RTDB init/rules/kết nối.',
      );
    }
    return key;
  }

  /// đính kèm info MoMo sau khi backend trả về payUrl/orderId
  Future<void> attachMomoInfo({
    required String paymentId,
    String? orderId,
    String? payUrl,
  }) async {
    if (paymentId.isEmpty) {
      throw Exception('paymentId rỗng');
    }
    await db.child('payments/$paymentId').update({
  'method': 'momo',
  if (orderId != null) 'orderId': orderId,
  if (payUrl != null) 'payUrl': payUrl,

  // ✅ thêm 2 field mirror
  if (orderId != null) 'momoOrderId': orderId,
  if (payUrl != null) 'momoPayUrl': payUrl,
});

  }

  /// ================== DOANH THU THEO THÁNG ==================
  /// key: yyyy-MM | value: tổng tiền
  Stream<Map<String, int>> streamMonthlyRevenue() {
    return db.child('payments').onValue.map((event) {
      final value = event.snapshot.value;
      if (!event.snapshot.exists || value == null) return {};

      final map = _asMap(value);
      if (map == null) return {};

      final Map<String, int> result = {};

      for (final p in map.values) {
        final pm = _asMap(p);
        if (pm == null) continue;

        if ((pm['status']?.toString()) != 'paid') continue;

        final int amount = _asInt(pm['amount']);
        final int? confirmedAt = _asIntOrNull(pm['confirmedAt']);
        if (confirmedAt == null) continue;

        final date = DateTime.fromMillisecondsSinceEpoch(confirmedAt);
        final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';

        result[key] = (result[key] ?? 0) + amount;
      }

      return result;
    });
  }

  /// Chặn spam: user chỉ có 1 payment pending
  Future<bool> hasPendingPayment(String userId) async {
    final snap = await db.child('payments').get();
    final value = snap.value;
    if (!snap.exists || value == null) return false;

    final map = _asMap(value);
    if (map == null) return false;

    return map.values.any((p) {
      final pm = _asMap(p);
      if (pm == null) return false;
      return pm['userId']?.toString() == userId &&
          pm['status']?.toString() == 'pending';
    });
  }

  /// ================== USER: LỊCH SỬ THANH TOÁN ==================
  Stream<List<Payment>> streamUserPayments(String userId) {
    return db
        .child('payments')
        .orderByChild('userId')
        .equalTo(userId)
        .onValue
        .map(_mapPayments);
  }

  /// Admin: payment pending
  Stream<List<Payment>> streamPendingPayments() {
    return db
        .child('payments')
        .orderByChild('status')
        .equalTo('pending')
        .onValue
        .map(_mapPayments);
  }

  /// Admin: tất cả payment (lịch sử + thống kê)
  Stream<List<Payment>> streamAllPayments() {
    return db.child('payments').onValue.map(_mapPayments);
  }

  /// Admin xác nhận
  Future<void> markPaid(String id) async {
    if (id.isEmpty) throw Exception('payment id rỗng');
    await db.child('payments/$id').update({
      'status': 'paid',
      'confirmedAt': ServerValue.timestamp,
    });
  }

  /// Admin từ chối
  Future<void> reject(String id) async {
    if (id.isEmpty) throw Exception('payment id rỗng');
    await db.child('payments/$id').update({
      'status': 'rejected',
      'confirmedAt': ServerValue.timestamp,
    });
  }

  /// KPI doanh thu
  Stream<int> streamTotalRevenue() {
    return db.child('payments').onValue.map((event) {
      final value = event.snapshot.value;
      if (!event.snapshot.exists || value == null) return 0;

      final map = _asMap(value);
      if (map == null) return 0;

      int sum = 0;
      for (final p in map.values) {
        final pm = _asMap(p);
        if (pm == null) continue;
        if (pm['status']?.toString() != 'paid') continue;
        sum += _asInt(pm['amount']);
      }
      return sum;
    });
  }

  /// Map helper
  List<Payment> _mapPayments(DatabaseEvent event) {
    final value = event.snapshot.value;
    if (!event.snapshot.exists || value == null) return [];

    final map = _asMap(value);
    if (map == null) return [];

    final items = <Payment>[];
    for (final entry in map.entries) {
      final k = entry.key.toString();
      final data = _asMap(entry.value) ?? <String, dynamic>{};
      items.add(Payment.fromRealtime(k, data));
    }

    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<void> deletePayment(String id) async {
    if (id.isEmpty) throw Exception('payment id rỗng');
    await db.child('payments/$id').remove();
  }

  // ================== Safe helpers ==================

  Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map) {
      return Map<String, dynamic>.from(v);
    }
    return null;
  }

  int _asInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  int? _asIntOrNull(dynamic v) {
    if (v == null) return null;
    final x = _asInt(v);
    return x == 0 ? null : x;
  }
}
