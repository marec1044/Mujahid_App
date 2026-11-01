enum FajrCheckInStatus { prayed, needReminder, skipToday }

enum CheckInVisibility { onlyMe, circleMembers }

class FajrCheckIn {
  const FajrCheckIn({
    required this.id,
    required this.circleId,
    required this.userId,
    required this.dayKey,
    required this.status,
    this.visibility = CheckInVisibility.onlyMe,
    required this.createdAt,
  });

  final String id;
  final String circleId;
  final String userId;

  /// Local calendar day in YYYY-MM-DD form; do not infer a missed prayer
  /// from a missing document.
  final String dayKey;
  final FajrCheckInStatus status;
  final CheckInVisibility visibility;
  final DateTime createdAt;
}
