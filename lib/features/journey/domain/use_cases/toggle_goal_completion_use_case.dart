import '../entities/daily_progress.dart';
import '../entities/goal.dart';
import '../repositories/journey_repository.dart';
import '../services/day_completion_calculator.dart';

class ToggleGoalCompletion {
  const ToggleGoalCompletion(this._repository);

  final JourneyRepository _repository;

  Future<DailyProgress?> call({
    required String journeyId,
    required String goalId,
    required bool isCompleted,
    required List<Goal> goals,
  }) async {
    await _repository.toggleGoalCompletion(
      journeyId,
      goalId,
      isCompleted,
    );

    final progress = await _repository.getTodayProgress(journeyId);
    if (progress == null) return null;

    final state = calculateDayCompletionState(
      goals,
      progress.goalCompletions,
    );

    return DailyProgress(
      journeyId: progress.journeyId,
      date: progress.date,
      goalCompletions: progress.goalCompletions,
      state: state,
    );
  }
}
