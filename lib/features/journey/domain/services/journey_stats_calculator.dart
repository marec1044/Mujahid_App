import '../entities/day_completion_state.dart';
import '../entities/daily_progress.dart';

/// Calculates total days elapsed since the journey start date, inclusive.
///
/// Day 1 is the start date itself, so a journey started today returns 1.
int calculateTotalDaysElapsed(DateTime startDate) {
  final now = DateTime.now();
  return now.difference(startDate).inDays + 1;
}

/// Calculates the current streak from daily progress history.
///
/// The streak counts consecutive days (most recent first) where the day state
/// is [DayCompletionState.completed] or [DayCompletionState.partial]. The
/// streak ends as soon as we encounter:
/// - a day with state [DayCompletionState.missed], or
/// - a gap in dates (a calendar day with no [DailyProgress] record at all).
///
/// Returns 0 if history is empty or the most recent day is missed/gapped.
int calculateCurrentStreak(List<DailyProgress> history) {
  if (history.isEmpty) return 0;

  // Sort by date descending so the most recent day comes first.
  final sorted = List<DailyProgress>.from(history)
    ..sort((a, b) => b.date.compareTo(a.date));

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final mostRecentDate = DateTime(
    sorted.first.date.year,
    sorted.first.date.month,
    sorted.first.date.day,
  );

  // Inactivity check: if the most recent record is 2+ days before today,
  // the streak is broken regardless of stored states — there are no records
  // for the missed days, so they count as missed.
  final daysSinceMostRecent = today.difference(mostRecentDate).inDays;
  if (daysSinceMostRecent >= 2) return 0;

  int streak = 0;

  for (int i = 0; i < sorted.length; i++) {
    final progress = sorted[i];

    // For all but the first record, verify the date is exactly one day
    // before the previous record. A mismatch means a gap — streak ends.
    if (i > 0) {
      final previous = sorted[i - 1];
      final expected = DateTime(
        previous.date.year,
        previous.date.month,
        previous.date.day,
      ).subtract(const Duration(days: 1));

      if (progress.date.year != expected.year ||
          progress.date.month != expected.month ||
          progress.date.day != expected.day) {
        break;
      }
    }

    // Missed day — streak ends.
    if (progress.state == DayCompletionState.missed) {
      break;
    }

    // Completed or partial — extend the streak.
    streak++;
  }

  return streak;
}
