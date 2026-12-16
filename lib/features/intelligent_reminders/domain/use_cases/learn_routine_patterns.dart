import '../entities/routine_activity_type.dart';
import '../entities/routine_completion_event.dart';
import '../entities/routine_pattern.dart';

/// Converts completion events into one independent pattern per activity type.
///
/// The learner is deliberately deterministic and local. It uses 30-minute
/// time buckets so a single unusual day cannot move a user's learned slot.
class LearnRoutinePatterns {
  const LearnRoutinePatterns({
    this.minimumEvents = 5,
    this.minimumDistinctDays = 3,
    this.bucketMinutes = 30,
  });

  final int minimumEvents;
  final int minimumDistinctDays;
  final int bucketMinutes;

  List<RoutinePattern> call(Iterable<RoutineCompletionEvent> events) {
    final byType = <RoutineActivityType, List<RoutineCompletionEvent>>{};
    for (final event in events) {
      byType.putIfAbsent(event.activityType, () => []).add(event);
    }

    return [
      for (final type in RoutineActivityType.values)
        _learnType(type, byType[type] ?? const []),
    ];
  }

  RoutinePattern _learnType(
    RoutineActivityType type,
    List<RoutineCompletionEvent> events,
  ) {
    if (events.isEmpty) {
      return RoutinePattern(
        activityType: type,
        activityKey: '',
        anchorMinutes: 0,
        sampleCount: 0,
        distinctDays: 0,
        confidence: 0,
        isEligible: false,
      );
    }

    final byKey = <String, List<RoutineCompletionEvent>>{};
    for (final event in events) {
      byKey.putIfAbsent(event.activityKey, () => []).add(event);
    }
    final strongest = byKey.values.reduce(
      (left, right) => left.length >= right.length ? left : right,
    );
    final buckets = <int, List<RoutineCompletionEvent>>{};
    for (final event in strongest) {
      final minutes = event.occurredAt.hour * 60 + event.occurredAt.minute;
      final bucket = (minutes ~/ bucketMinutes) * bucketMinutes;
      buckets.putIfAbsent(bucket, () => []).add(event);
    }
    final strongestBucket = buckets.entries.reduce(
      (left, right) => left.value.length >= right.value.length ? left : right,
    );
    final days = {for (final event in strongest) _localDay(event.occurredAt)};
    final confidence = strongestBucket.value.length / strongest.length;

    return RoutinePattern(
      activityType: type,
      activityKey: strongest.first.activityKey,
      anchorMinutes: strongestBucket.key,
      sampleCount: strongest.length,
      distinctDays: days.length,
      confidence: confidence,
      isEligible:
          strongest.length >= minimumEvents &&
          days.length >= minimumDistinctDays,
    );
  }

  String _localDay(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
