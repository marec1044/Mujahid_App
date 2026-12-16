import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_completion_event.dart';
import 'package:mujahid/features/intelligent_reminders/domain/use_cases/learn_routine_patterns.dart';

void main() {
  RoutineCompletionEvent event(
    RoutineActivityType type,
    int day,
    int hour, {
    String key = 'default',
  }) => RoutineCompletionEvent(
    id: '$type-$day-$hour-$key',
    activityType: type,
    activityKey: key,
    occurredAt: DateTime(2026, 1, day, hour),
  );

  test('learns each activity type independently after enough evidence', () {
    final events = [
      for (final day in [1, 2, 3, 4, 5])
        event(RoutineActivityType.adhkar, day, 21, key: 'evening'),
      for (final day in [1, 2, 3, 4]) event(RoutineActivityType.tasbih, day, 9),
    ];

    final patterns = const LearnRoutinePatterns()(events);
    final adhkar = patterns.firstWhere(
      (pattern) => pattern.activityType == RoutineActivityType.adhkar,
    );
    final tasbih = patterns.firstWhere(
      (pattern) => pattern.activityType == RoutineActivityType.tasbih,
    );
    final quran = patterns.firstWhere(
      (pattern) => pattern.activityType == RoutineActivityType.quran,
    );

    expect(adhkar.isEligible, isTrue);
    expect(adhkar.anchorMinutes, 21 * 60);
    expect(tasbih.isEligible, isFalse);
    expect(quran.sampleCount, 0);
  });

  test('uses the most frequent time bucket', () {
    final events = [
      event(RoutineActivityType.adhkar, 1, 21, key: 'evening'),
      event(RoutineActivityType.adhkar, 2, 21, key: 'evening'),
      event(RoutineActivityType.adhkar, 3, 21, key: 'evening'),
      event(RoutineActivityType.adhkar, 4, 22, key: 'evening'),
      event(RoutineActivityType.adhkar, 5, 21, key: 'evening'),
    ];

    final pattern = const LearnRoutinePatterns()(events).first;
    expect(pattern.anchorMinutes, 21 * 60);
    expect(pattern.confidence, .8);
  });
}
