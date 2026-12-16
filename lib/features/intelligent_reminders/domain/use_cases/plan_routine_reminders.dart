import '../entities/prayer_quiet_window.dart';
import '../entities/routine_pattern.dart';
import '../entities/routine_reminder_candidate.dart';

class PlanRoutineReminders {
  const PlanRoutineReminders({
    this.maxPerDay = 3,
    this.quietStartMinutes = 22 * 60 + 30,
    this.quietEndMinutes = 6 * 60,
    this.prayerDelay = const Duration(minutes: 25),
  });

  final int maxPerDay;
  final int quietStartMinutes;
  final int quietEndMinutes;
  final Duration prayerDelay;

  List<RoutineReminderCandidate> call({
    required Iterable<RoutinePattern> patterns,
    DateTime? now,
    Iterable<PrayerQuietWindow> prayerWindows = const [],
  }) {
    final reference = now ?? DateTime.now();
    final eligible = patterns.where((pattern) => pattern.isEligible).toList()
      ..sort(
        (left, right) =>
            left.activityType.index.compareTo(right.activityType.index),
      );
    final result = <RoutineReminderCandidate>[];
    for (final pattern in eligible.take(maxPerDay)) {
      var scheduled = _atNextOccurrence(pattern.anchorMinutes, reference);
      scheduled = _moveOutsideQuietHours(scheduled);
      scheduled = _moveOutsidePrayerWindows(scheduled, prayerWindows);
      result.add(
        RoutineReminderCandidate(
          activityType: pattern.activityType,
          activityKey: pattern.activityKey,
          scheduledAt: scheduled,
          anchorMinutes: pattern.anchorMinutes,
        ),
      );
    }
    return result
      ..sort((left, right) => left.scheduledAt.compareTo(right.scheduledAt));
  }

  DateTime _atNextOccurrence(int minutes, DateTime now) {
    final today = DateTime(
      now.year,
      now.month,
      now.day,
      minutes ~/ 60,
      minutes % 60,
    );
    return today.isAfter(now) ? today : today.add(const Duration(days: 1));
  }

  DateTime _moveOutsideQuietHours(DateTime value) {
    final minutes = value.hour * 60 + value.minute;
    final inLateQuiet = minutes >= quietStartMinutes;
    final inEarlyQuiet = minutes < quietEndMinutes;
    if (!inLateQuiet && !inEarlyQuiet) return value;
    final day = inLateQuiet ? value.add(const Duration(days: 1)) : value;
    return DateTime(
      day.year,
      day.month,
      day.day,
      quietEndMinutes ~/ 60,
      quietEndMinutes % 60,
    );
  }

  DateTime _moveOutsidePrayerWindows(
    DateTime value,
    Iterable<PrayerQuietWindow> windows,
  ) {
    var result = value;
    for (final window in windows) {
      if (window.contains(result)) result = window.end.add(prayerDelay);
    }
    return _moveOutsideQuietHours(result);
  }
}
