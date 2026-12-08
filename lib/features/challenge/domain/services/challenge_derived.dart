import '../challenge_constants.dart';
import '../entities/task_record.dart';

/// Injectable time source for challenge derivations and the fake repository.
typedef ChallengeClock = DateTime Function();

/// Strips time and timezone noise, keeping the local calendar date.
DateTime challengeDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Full calendar days between [startDate] and the clock's date.
///
/// The start date is day 1, so it has elapsed 0. This deliberately compares
/// UTC calendar dates instead of subtracting [Duration]s: crossing local
/// midnight starts the next challenge day even if fewer than 24 hours passed.
int challengeElapsedDays(DateTime startDate, ChallengeClock clock) {
  final start = challengeDateOnly(startDate);
  final today = challengeDateOnly(clock());
  final startUtc = DateTime.utc(start.year, start.month, start.day);
  final todayUtc = DateTime.utc(today.year, today.month, today.day);
  return todayUtc.difference(startUtc).inDays;
}

/// 1-based current challenge day, clamped to 1..30.
///
/// Day 31 still reports day 30 for display purposes; use
/// [challengeDay31Arrived] to know that the run is over.
int challengeCurrentDay(DateTime startDate, ChallengeClock clock) {
  final elapsed = challengeElapsedDays(startDate, clock);
  if (elapsed < 0) return 1;
  final day = elapsed + 1;
  return day > kChallengeDayCount ? kChallengeDayCount : day;
}

/// True once day 31 has arrived.
bool challengeDay31Arrived(DateTime startDate, ChallengeClock clock) =>
    challengeElapsedDays(startDate, clock) >= kChallengeDayCount;

/// True while today still belongs to day 1..30 and can be edited.
bool challengeCanEditToday(DateTime startDate, ChallengeClock clock) {
  final elapsed = challengeElapsedDays(startDate, clock);
  return elapsed >= 0 && elapsed < kChallengeDayCount;
}

/// Number of done tasks for one day. Out-of-range days count as zero.
int challengeDayTaskCount(Iterable<TaskRecord> records, int dayIndex) {
  if (dayIndex < 1 || dayIndex > kChallengeDayCount) return 0;
  final latest = _latestRecords(records);
  return _doneCountForDay(latest, dayIndex);
}

/// Done percentage for one day, rounded like the existing UI.
int challengeDayPercent(Iterable<TaskRecord> records, int dayIndex) =>
    (challengeDayTaskCount(records, dayIndex) / kChallengeTasksPerDay * 100)
        .round();

/// Number of done tasks for the current day.
int challengeTodayTaskCount(
  DateTime startDate,
  Iterable<TaskRecord> records,
  ChallengeClock clock,
) {
  if (challengeElapsedDays(startDate, clock) < 0) return 0;
  return challengeDayTaskCount(records, challengeCurrentDay(startDate, clock));
}

/// Done percentage for the current day, rounded like the existing UI.
int challengeTodayPercent(
  DateTime startDate,
  Iterable<TaskRecord> records,
  ChallengeClock clock,
) =>
    (challengeTodayTaskCount(startDate, records, clock) /
            kChallengeTasksPerDay *
            100)
        .round();

/// A day is fully completed only when all five tasks are explicitly done.
bool challengeDayFullyCompleted(Iterable<TaskRecord> records, int dayIndex) =>
    challengeDayTaskCount(records, dayIndex) == kChallengeTasksPerDay;

/// Whether [task] is explicitly done on [dayIndex].
bool challengeTaskDone(
  Iterable<TaskRecord> records,
  int dayIndex,
  ChallengeTask task,
) {
  if (dayIndex < 1 || dayIndex > kChallengeDayCount) return false;
  return _latestRecords(records)[(dayIndex, task)]?.done ?? false;
}

/// True when day 30 has arrived and all five of its tasks are done.
bool challengeDay30FullyCompleted(
  DateTime startDate,
  Iterable<TaskRecord> records,
  ChallengeClock clock,
) {
  if (challengeElapsedDays(startDate, clock) < kChallengeDayCount - 1) {
    return false;
  }
  return challengeDayFullyCompleted(records, kChallengeDayCount);
}

/// Completion is reachable when day 30 is 5/5 or day 31 has arrived.
bool challengeIsComplete(
  DateTime startDate,
  Iterable<TaskRecord> records,
  ChallengeClock clock,
) =>
    challengeDay31Arrived(startDate, clock) ||
    challengeDay30FullyCompleted(startDate, records, clock);

/// Total explicitly done tasks, counted once per day/task slot.
int challengeTotalTasksDone(Iterable<TaskRecord> records) {
  final latest = _latestRecords(records);
  return latest.values.where((record) => record.done).length;
}

/// Overall progress as done slots divided by 150, clamped to 0..1.
double challengeOverallProgress(Iterable<TaskRecord> records) {
  final done = challengeTotalTasksDone(records);
  final progress = done / kChallengeTotalTaskSlots;
  if (progress < 0) return 0;
  if (progress > 1) return 1;
  return progress;
}

/// Overall progress as a rounded percentage.
int challengeOverallPercent(Iterable<TaskRecord> records) =>
    (challengeOverallProgress(records) * 100).round();

/// Number of days with all five tasks done.
int challengeFullyCompletedDays(Iterable<TaskRecord> records) {
  final latest = _latestRecords(records);
  var completed = 0;
  for (var day = 1; day <= kChallengeDayCount; day++) {
    if (_doneCountForDay(latest, day) == kChallengeTasksPerDay) {
      completed++;
    }
  }
  return completed;
}

/// Longest run of consecutive fully completed days.
///
/// A skipped or partially completed day breaks the run.
int challengeLongestFullStreak(Iterable<TaskRecord> records) {
  final latest = _latestRecords(records);
  var longest = 0;
  var current = 0;
  for (var day = 1; day <= kChallengeDayCount; day++) {
    if (_doneCountForDay(latest, day) == kChallengeTasksPerDay) {
      current++;
      if (current > longest) longest = current;
    } else {
      current = 0;
    }
  }
  return longest;
}

Map<(int, ChallengeTask), TaskRecord> _latestRecords(
  Iterable<TaskRecord> records,
) {
  final latest = <(int, ChallengeTask), TaskRecord>{};
  for (final record in records) {
    if (record.dayIndex < 1 || record.dayIndex > kChallengeDayCount) {
      continue;
    }
    // Later records win, mirroring setTask replacing an explicit change.
    latest[(record.dayIndex, record.task)] = record;
  }
  return latest;
}

int _doneCountForDay(
  Map<(int, ChallengeTask), TaskRecord> latest,
  int dayIndex,
) {
  var done = 0;
  for (final task in ChallengeTask.values) {
    if (latest[(dayIndex, task)]?.done ?? false) done++;
  }
  return done;
}
