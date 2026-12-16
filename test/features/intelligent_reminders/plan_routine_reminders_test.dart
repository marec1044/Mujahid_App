import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/prayer_quiet_window.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_pattern.dart';
import 'package:mujahid/features/intelligent_reminders/domain/use_cases/plan_routine_reminders.dart';

void main() {
  RoutinePattern pattern(RoutineActivityType type, int hour) => RoutinePattern(
    activityType: type,
    activityKey: type.name,
    anchorMinutes: hour * 60,
    sampleCount: 5,
    distinctDays: 3,
    confidence: 1,
    isEligible: true,
  );

  test('keeps the RT budget at three and distributes tracks', () {
    final result = const PlanRoutineReminders()(
      patterns: [
        pattern(RoutineActivityType.adhkar, 8),
        pattern(RoutineActivityType.tasbih, 12),
        pattern(RoutineActivityType.quran, 20),
      ],
      now: DateTime(2026, 1, 1, 7),
    );

    expect(result, hasLength(3));
    expect(
      result.map((item) => item.activityType),
      containsAll([
        RoutineActivityType.adhkar,
        RoutineActivityType.tasbih,
        RoutineActivityType.quran,
      ]),
    );
  });

  test('moves a reminder out of quiet hours and prayer time', () {
    final result = const PlanRoutineReminders()(
      patterns: [pattern(RoutineActivityType.adhkar, 6)],
      now: DateTime(2026, 1, 1, 12),
      prayerWindows: [
        PrayerQuietWindow(
          start: DateTime(2026, 1, 2, 6),
          end: DateTime(2026, 1, 2, 6, 20),
        ),
      ],
    );

    expect(result.single.scheduledAt, DateTime(2026, 1, 2, 6, 45));
  });
}
