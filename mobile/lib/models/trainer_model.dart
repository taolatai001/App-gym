class Trainer {
  final String id;
  final String name;
  final String imageUrl;
  final bool isActive;

  Trainer({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.isActive,
  });

  factory Trainer.fromRealtime(String id, Map data) {
    return Trainer(
      id: id,
      name: data['name'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'imageUrl': imageUrl,
      'isActive': isActive,
    };
  }
}
