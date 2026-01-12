class Registration {
  final String id;
  final String userId;
  final String packageId;
  final DateTime startAt;
  final DateTime endAt;
  final bool paid;
  final String paymentMethod;
  final DateTime createdAt;

  Registration({
    required this.id,
    required this.userId,
    required this.packageId,
    required this.startAt,
    required this.endAt,
    required this.paid,
    required this.paymentMethod,
    required this.createdAt,
  });

  /// ✅ Helper: parse timestamp an toàn (int/double/String/null)
  static int _asInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  static String _asString(dynamic v) => (v ?? '').toString();

  static bool _asBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = (v ?? '').toString().toLowerCase().trim();
    return s == 'true' || s == '1' || s == 'yes';
  }

  factory Registration.fromRealtime(String id, Map data) {
    final map = Map<String, dynamic>.from(data);

    final startMs = _asInt(map['startAt']);
    final endMs = _asInt(map['endAt']);
    final createdMs = _asInt(map['createdAt']);

    return Registration(
      id: id,
      userId: _asString(map['userId']),
      packageId: _asString(map['packageId']),
      startAt: DateTime.fromMillisecondsSinceEpoch(startMs),
      endAt: DateTime.fromMillisecondsSinceEpoch(endMs),
      paid: _asBool(map['paid']),
      paymentMethod: _asString(map['paymentMethod']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdMs),
    );
  }
}
