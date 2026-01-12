class AppNotification {
  final String id;
  final String title;
  final String body;
  final String toRole; // all | member | admin
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.toRole,
    required this.createdAt,
  });

  factory AppNotification.fromRealtime(String id, Map data) {
    return AppNotification(
      id: id,
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      toRole: data['toRole'] ?? 'all', // 👈 QUAN TRỌNG
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        data['createdAt'] ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}
