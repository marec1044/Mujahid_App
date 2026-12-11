class FajrSchedule {
  const FajrSchedule({
    required this.id,
    required this.groupId,
    required this.ownerUid,
    required this.enabled,
    this.localNotificationEnabled = false,
    required this.offsetMinutes,
    required this.repeatDays,
    required this.timeZone,
    required this.calculationMethod,
    required this.retryCount,
    required this.retryIntervalMinutes,
    required this.sessionWindowMinutes,
    this.nextTriggerAt,
  });

  final String id;
  final String groupId;
  final String ownerUid;
  final bool enabled;
  final bool localNotificationEnabled;

  /// Negative values are before Fajr; positive values are after it.
  final int offsetMinutes;
  final List<int> repeatDays;
  final String timeZone;
  final String calculationMethod;
  final int retryCount;
  final int retryIntervalMinutes;
  final int sessionWindowMinutes;
  final DateTime? nextTriggerAt;
}
