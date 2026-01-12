class AppUser {
  final String id;
  final String name;
  final String phone;
  final String role; // admin | member
  final String tier; // none | gold | platinum | diamond
  final DateTime createdAt;

  AppUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.tier,
    required this.createdAt,
  });

  factory AppUser.fromRealtime(String id, Map data) {
    return AppUser(
      id: id,
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      role: data['role'] ?? 'member',

      // ✅ FIX QUAN TRỌNG
      tier: (data['tier'] ?? 'none').toString().toLowerCase(),

      createdAt: data['createdAt'] is int
          ? DateTime.fromMillisecondsSinceEpoch(data['createdAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'role': role,
      'tier': tier,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }
}
