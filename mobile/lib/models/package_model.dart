class GymPackage {
  final String id;
  final String name;
  final int price;
  final int duration;
  final bool isActive;

  GymPackage({
    required this.id,
    required this.name,
    required this.price,
    required this.duration,
    required this.isActive,
  });

  /// ✅ THÊM DÒNG NÀY
  int get durationDays => duration;

  factory GymPackage.fromRealtime(String id, Map data) {
    return GymPackage(
      id: id,
      name: data['name'],
      price: data['price'],
      duration: data['duration'],
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'duration': duration,
      'isActive': isActive,
    };
  }
}
