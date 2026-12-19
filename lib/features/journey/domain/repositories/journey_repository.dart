import '../entities/battle_type.dart';
import '../entities/day_answer.dart';
import '../entities/journey.dart';

/// Persistence contract for the single personal Journey.
///
/// Only explicit [DayAnswer]s are stored. Day number, elapsed days, pending,
/// future and streak are all derived elsewhere from dates.
abstract interface class JourneyRepository {
  /// Streams all journeys, newest first, including ended journeys.
  Stream<List<Journey>> watchJourneys();

  /// Streams the most recent active journey, or null when none is active.
  Stream<Journey?> watchActiveJourney();

  /// Starts a new active journey. Any previously active journey is ended.
  Future<Journey> startJourney(BattleType battleType);

  /// Ends the current active journey.
  ///
  /// Throws [StateError] when no journey is active.
  Future<void> endActiveJourney();

  /// Records or replaces today's answer for the active journey.
  ///
  /// Throws [StateError] when no journey is active.
  Future<void> answerToday(bool completed);

  /// Streams the explicit answers for [journeyId], oldest date first.
  Stream<List<DayAnswer>> watchDayAnswers(String journeyId);
}
