class ScheduleItem {
  final String id;
  final String trainerName;
  final String trainerImageUrl;
  final DateTime startAt;
  final DateTime endAt;
  final int capacity;
  final String slot;
  final String note;

  ScheduleItem({
    required this.id,
    required this.trainerName,
    required this.trainerImageUrl,
    required this.startAt,
    required this.endAt,
    required this.capacity,
    required this.slot,
    required this.note,
  });

  factory ScheduleItem.fromRealtime(String id, Map data) {
    return ScheduleItem(
      id: id,
      trainerName: data['trainerName'] ?? 'Chưa rõ',
      trainerImageUrl: data['trainerImageUrl'] ?? '',
      startAt: DateTime.fromMillisecondsSinceEpoch(data['startAt']),
      endAt: DateTime.fromMillisecondsSinceEpoch(data['endAt']),
      capacity: data['capacity'] ?? 0,
      slot: data['slot'] ?? '',
      note: data['note'] ?? '',
    );
  }
}
