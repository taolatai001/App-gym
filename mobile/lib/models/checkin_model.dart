class Checkin {
  final String scheduleId;
  final String userId;
  final DateTime at;
  final String byAdminId;

  Checkin({
    required this.scheduleId,
    required this.userId,
    required this.at,
    required this.byAdminId,
  });

  factory Checkin.fromRealtime(
    String scheduleId,
    String userId,
    Map data,
  ) {
    return Checkin(
      scheduleId: scheduleId,
      userId: userId,
      at: DateTime.fromMillisecondsSinceEpoch(data['at']),
      byAdminId: data['byAdminId'],
    );
  }
}
