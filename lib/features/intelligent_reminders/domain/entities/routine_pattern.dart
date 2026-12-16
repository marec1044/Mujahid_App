import 'routine_activity_type.dart';

class RoutinePattern {
  const RoutinePattern({
    required this.activityType,
    required this.activityKey,
    required this.anchorMinutes,
    required this.sampleCount,
    required this.distinctDays,
    required this.confidence,
    required this.isEligible,
  });

  final RoutineActivityType activityType;
  final String activityKey;
  final int anchorMinutes;
  final int sampleCount;
  final int distinctDays;
  final double confidence;
  final bool isEligible;
}
