class Payment {
  final String id;
  final String userId;
  final String packageId;
  final String? packageName;
  final int amount;
  final String status; // pending | paid | rejected | canceled | expired | failed
  final String method; // momo | cash | manual | qr

  final String? orderId; // MoMo orderId
  final String? payUrl;  // MoMo payUrl

  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? expiresAt;

  Payment({
    required this.id,
    required this.userId,
    required this.packageId,
    required this.amount,
    required this.status,
    required this.method,
    required this.createdAt,
    this.packageName,
    this.orderId,
    this.payUrl,
    this.confirmedAt,
    this.expiresAt,
  });

  factory Payment.fromRealtime(String id, Map data) {
    int asInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.round();
      return int.tryParse('$v') ?? 0;
    }

    final createdMs = asInt(data['createdAt']);
    final confirmedMs = data['confirmedAt'] != null ? asInt(data['confirmedAt']) : null;
    final expiresMs = data['expiresAt'] != null ? asInt(data['expiresAt']) : null;

    return Payment(
      id: id,
      userId: (data['userId'] ?? '').toString(),
      packageId: (data['packageId'] ?? '').toString(),
      packageName: data['packageName']?.toString(),
      amount: asInt(data['amount']),
      status: (data['status'] ?? 'pending').toString(),
      method: (data['method'] ?? 'cash').toString(),
      orderId: data['orderId']?.toString() ?? data['momoOrderId']?.toString(),
      payUrl: data['payUrl']?.toString() ?? data['momoPayUrl']?.toString(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdMs == 0 ? DateTime.now().millisecondsSinceEpoch : createdMs),
      confirmedAt: confirmedMs != null ? DateTime.fromMillisecondsSinceEpoch(confirmedMs) : null,
      expiresAt: expiresMs != null ? DateTime.fromMillisecondsSinceEpoch(expiresMs) : null,
    );
  }
}
