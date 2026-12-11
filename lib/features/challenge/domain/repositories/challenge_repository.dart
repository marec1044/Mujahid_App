import '../entities/challenge.dart';
import '../entities/task_record.dart';

/// Persistence contract for the single personal 30-day challenge.
///
/// Only explicit [TaskRecord] changes are stored. Day number, percentages,
/// completed days, streaks and completion availability are all derived from
/// those records and the injected clock.
abstract interface class ChallengeRepository {
  /// Streams the most recent active challenge, or null when none is active.
  Stream<Challenge?> watchActiveChallenge();

  /// Starts a new active challenge today.
  ///
  /// Any previously active challenge is ended with
  /// [ChallengeStatus.abandoned], keeping its records intact.
  Future<Challenge> startChallenge();

  /// Ends the current active challenge with [ChallengeStatus.abandoned].
  ///
  /// Throws [StateError] when no challenge is active.
  Future<void> endActiveChallenge();

  /// Records or replaces one task for the current challenge day.
  ///
  /// [dayIndex] is 1-based. Past and future days are read-only, so this throws
  /// [StateError] when [dayIndex] is not the current day or when day 31 has
  /// already arrived. Throws [StateError] when no challenge is active and
  /// [RangeError] when [dayIndex] is outside 1..30.
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done);

  /// Streams the explicit task records for [challengeId], oldest day first.
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId);
}
