import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/intelligent_reminders/data/local/prayer_quiet_windows_provider.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_pattern.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import 'package:mujahid/features/intelligent_reminders/domain/use_cases/plan_routine_reminders.dart';

void main() {
  test('builds five prayer windows per day ordered chronologically', () {
    final windows = const PrayerQuietWindowsProvider(days: 2)(
      now: DateTime(2026, 1, 1),
    );

    expect(windows, hasLength(10));
    for (var i = 0; i < windows.length; i++) {
      final window = windows[i];
      expect(window.end.isAfter(window.start), isTrue);
      if (i > 0) {
        expect(
          window.start.isAfter(windows[i - 1].start) ||
              window.start.isAtSameMomentAs(windows[i - 1].start),
          isTrue,
        );
      }
    }
  });

  test('delays routine reminder that falls inside a prayer window', () {
    final windows = const PrayerQuietWindowsProvider(days: 1)(
      now: DateTime(2026, 1, 1),
    );
    final fajr = windows.first;
    final anchorMinutes = fajr.start.hour * 60 + fajr.start.minute;
    final result = const PlanRoutineReminders()(
      patterns: [
        RoutinePattern(
          activityType: RoutineActivityType.adhkar,
          activityKey: 'fajr',
          anchorMinutes: anchorMinutes,
          sampleCount: 5,
          distinctDays: 3,
          confidence: 1,
          isEligible: true,
        ),
      ],
      now: DateTime(2026, 1, 1),
      prayerWindows: windows,
    );

    expect(result.single.scheduledAt.isAfter(fajr.end), isTrue);
  });
}
