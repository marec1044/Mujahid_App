import 'routine_activity_type.dart';

class RoutineCompletionEvent {
  const RoutineCompletionEvent({
    required this.id,
    required this.activityType,
    required this.activityKey,
    required this.occurredAt,
    this.durationSeconds,
    this.count,
  });

  final String id;
  final RoutineActivityType activityType;
  final String activityKey;
  final DateTime occurredAt;
  final int? durationSeconds;
  final int? count;
}
