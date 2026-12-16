import 'routine_activity_type.dart';

class RoutineReminderCandidate {
  const RoutineReminderCandidate({
    required this.activityType,
    required this.activityKey,
    required this.scheduledAt,
    required this.anchorMinutes,
  });

  final RoutineActivityType activityType;
  final String activityKey;
  final DateTime scheduledAt;
  final int anchorMinutes;
}
