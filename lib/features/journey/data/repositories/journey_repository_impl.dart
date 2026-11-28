import 'dart:async';

import '../../domain/entities/daily_progress.dart';
import '../../domain/entities/goal.dart';
import '../../domain/entities/goal_completion.dart';
import '../../domain/entities/journey.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/entities/journey_status.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/day_completion_calculator.dart';
import '../../domain/services/battle_goals_provider.dart';

/// Temporary in-memory implementation of [JourneyRepository].
///
/// This is a placeholder so the Journey feature can be wired up and tested
/// end-to-end before a real persistence layer (local DB / Firebase) is added.
/// All state lives in memory and is lost on app restart.
class JourneyRepositoryImpl implements JourneyRepository {
  JourneyRepositoryImpl._internal();
  static final JourneyRepositoryImpl instance = JourneyRepositoryImpl._internal();
  factory JourneyRepositoryImpl() => instance;

  Journey? _activeJourney;
  final Map<String, List<DailyProgress>> _progressByJourney = {};
  final StreamController<Journey?> _journeyController =
      StreamController<Journey?>.broadcast();

  @override
  Future<Journey?> getActiveJourney() async {
    return _activeJourney;
  }

  @override
  Future<Journey> startJourney(BattleType battleType) async {
    final now = DateTime.now();
    final journey = Journey(
      id: 'journey_${now.millisecondsSinceEpoch}',
      battleType: battleType,
      startDate: now,
      totalDaysElapsed: 0,
      currentStreak: 0,
      status: JourneyStatus.active,
    );
    _activeJourney = journey;
    _progressByJourney[journey.id] = [];
    _journeyController.add(journey);
    return journey;
  }

  @override
  Future<DailyProgress?> getTodayProgress(String journeyId) async {
    final progresses = _progressByJourney[journeyId];
    if (progresses == null || progresses.isEmpty) return null;
    final today = DateTime.now();
    for (final p in progresses) {
      if (p.date.year == today.year &&
          p.date.month == today.month &&
          p.date.day == today.day) {
        return p;
      }
    }
    return null;
  }

  @override
  Future<void> toggleGoalCompletion(
    String journeyId,
    String goalId,
    bool isCompleted,
  ) async {
    final progresses = _progressByJourney[journeyId];
    if (progresses == null || progresses.isEmpty) return;

    final today = DateTime.now();
    final todayIndex = progresses.indexWhere(
      (p) =>
          p.date.year == today.year &&
          p.date.month == today.month &&
          p.date.day == today.day,
    );

    if (todayIndex == -1) {
      // Create today's progress with all goals not completed, then toggle
      final goals = _activeJourney != null
          ? getGoalsForBattle(_activeJourney!.battleType)
          : <Goal>[];
      final completions = goals
          .map((g) => GoalCompletion(goalId: g.id, isCompleted: false))
          .toList();
      final state = calculateDayCompletionState(goals, completions);
      final newProgress = DailyProgress(
        journeyId: journeyId,
        date: today,
        goalCompletions: completions,
        state: state,
      );
      _progressByJourney[journeyId] = [...progresses, newProgress];
      final updated = _progressByJourney[journeyId]![todayIndex];
      final updatedCompletions = updated.goalCompletions.map((c) {
        if (c.goalId == goalId) {
          return GoalCompletion(goalId: c.goalId, isCompleted: isCompleted);
        }
        return c;
      }).toList();
      final updatedState = calculateDayCompletionState(goals, updatedCompletions);
      _progressByJourney[journeyId]![todayIndex] = DailyProgress(
        journeyId: updated.journeyId,
        date: updated.date,
        goalCompletions: updatedCompletions,
        state: updatedState,
      );
      return;
    }

    final current = progresses[todayIndex];
    final updatedCompletions = current.goalCompletions.map((c) {
      if (c.goalId == goalId) {
        return GoalCompletion(goalId: c.goalId, isCompleted: isCompleted);
      }
      return c;
    }).toList();

    final goals = _activeJourney != null
        ? getGoalsForBattle(_activeJourney!.battleType)
        : <Goal>[];
    final updatedState = calculateDayCompletionState(goals, updatedCompletions);

    _progressByJourney[journeyId]![todayIndex] = DailyProgress(
      journeyId: current.journeyId,
      date: current.date,
      goalCompletions: updatedCompletions,
      state: updatedState,
    );
  }

  @override
  Future<List<DailyProgress>> getProgressHistory(String journeyId) async {
    return _progressByJourney[journeyId] ?? [];
  }

  @override
  Stream<Journey?> watchActiveJourney() {
    _journeyController.add(_activeJourney);
    return _journeyController.stream;
  }

  void dispose() {
    _journeyController.close();
  }
}
