import '../../domain/challenge_constants.dart';
import '../../domain/entities/challenge.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/services/challenge_derived.dart';

/// One derived day in the thirty-day strip.
class ChallengeDayEntry {
  const ChallengeDayEntry({
    required this.dayNumber,
    required this.completedCount,
    required this.isToday,
    required this.isUpcoming,
  });

  /// 1-based challenge day.
  final int dayNumber;
  final int completedCount;
  final bool isToday;
  final bool isUpcoming;
}

/// Everything the Challenge screens need for one active challenge.
///
/// Only [challenge] and [records] come from storage. Every count, percentage,
/// completion flag and strip entry is derived with the injected clock.
class ChallengeData {
  const ChallengeData({
    required this.challenge,
    required this.records,
    required this.currentDay,
    required this.elapsedDays,
    required this.day31Arrived,
    required this.canEditToday,
    required this.todayCompletedCount,
    required this.todayPercent,
    required this.todayProgress,
    required this.todayTaskStates,
    required this.totalTasksDone,
    required this.overallPercent,
    required this.overallProgress,
    required this.fullyCompletedDays,
    required this.longestFullStreak,
    required this.day30FullyCompleted,
    required this.isComplete,
    required this.days,
  });

  factory ChallengeData.from({
    required Challenge challenge,
    required Iterable<TaskRecord> records,
    required ChallengeClock clock,
  }) {
    final recordList = records.toList();
    final elapsed = challengeElapsedDays(challenge.startDate, clock);
    final currentDay = challengeCurrentDay(challenge.startDate, clock);
    final day31Arrived = challengeDay31Arrived(challenge.startDate, clock);
    final todayCompleted = challengeTodayTaskCount(
      challenge.startDate,
      recordList,
      clock,
    );

    final days = <ChallengeDayEntry>[
      for (var day = 1; day <= kChallengeDayCount; day++)
        ChallengeDayEntry(
          dayNumber: day,
          completedCount: challengeDayTaskCount(recordList, day),
          isToday: !day31Arrived && day == currentDay,
          isUpcoming: !day31Arrived && day > currentDay,
        ),
    ];

    return ChallengeData(
      challenge: challenge,
      records: List<TaskRecord>.unmodifiable(recordList),
      currentDay: currentDay,
      elapsedDays: elapsed < 0 ? 0 : elapsed,
      day31Arrived: day31Arrived,
      canEditToday: challengeCanEditToday(challenge.startDate, clock),
      todayCompletedCount: todayCompleted,
      todayPercent: challengeTodayPercent(
        challenge.startDate,
        recordList,
        clock,
      ),
      todayProgress: todayCompleted / kChallengeTasksPerDay,
      todayTaskStates: List<bool>.unmodifiable([
        for (final task in ChallengeTask.values)
          challengeTaskDone(recordList, currentDay, task),
      ]),
      totalTasksDone: challengeTotalTasksDone(recordList),
      overallPercent: challengeOverallPercent(recordList),
      overallProgress: challengeOverallProgress(recordList),
      fullyCompletedDays: challengeFullyCompletedDays(recordList),
      longestFullStreak: challengeLongestFullStreak(recordList),
      day30FullyCompleted: challengeDay30FullyCompleted(
        challenge.startDate,
        recordList,
        clock,
      ),
      isComplete: challengeIsComplete(challenge.startDate, recordList, clock),
      days: List<ChallengeDayEntry>.unmodifiable(days),
    );
  }

  final Challenge challenge;
  final List<TaskRecord> records;

  /// 1-based current day, clamped to 1..30.
  final int currentDay;
  final int elapsedDays;
  final bool day31Arrived;
  final bool canEditToday;

  final int todayCompletedCount;
  final int todayPercent;
  final double todayProgress;

  /// Done state for each task in [ChallengeTask.values] order.
  final List<bool> todayTaskStates;

  final int totalTasksDone;
  final int overallPercent;
  final double overallProgress;
  final int fullyCompletedDays;
  final int longestFullStreak;
  final bool day30FullyCompleted;
  final bool isComplete;

  final List<ChallengeDayEntry> days;
}

/// Explicit states for the Challenge cubit.
sealed class ChallengeState {
  const ChallengeState();
}

final class ChallengeLoading extends ChallengeState {
  const ChallengeLoading();
}

final class ChallengeNotStarted extends ChallengeState {
  const ChallengeNotStarted();
}

final class ChallengeError extends ChallengeState {
  const ChallengeError(this.message, {this.title = 'تعذّر تحميل تحديك'});

  final String message;
  final String title;
}

final class ChallengeInProgress extends ChallengeState {
  const ChallengeInProgress(this.data);

  final ChallengeData data;
}

final class ChallengeCompleted extends ChallengeState {
  const ChallengeCompleted(this.data);

  final ChallengeData data;
}
