import '../entities/goal.dart';
import '../entities/goal_completion.dart';
import '../entities/day_completion_state.dart';

/// Pure, storage-agnostic calculator that determines the [DayCompletionState]
/// for a single day based on the battle's goals and their completion status.
///
/// Logic:
/// - ALL core goals completed → [DayCompletionState.completed]
/// - ANY goal completed but not all core → [DayCompletionState.partial]
/// - NONE completed → [DayCompletionState.missed]
DayCompletionState calculateDayCompletionState(
  List<Goal> goals,
  List<GoalCompletion> completions,
) {
  final completionMap = {for (final c in completions) c.goalId: c.isCompleted};

  final anyCompleted = goals.any((g) => completionMap[g.id] == true);
  if (!anyCompleted) return DayCompletionState.missed;

  final coreGoals = goals.where((g) => g.isCore).toList();
  final allCoreCompleted =
      coreGoals.isNotEmpty &&
      coreGoals.every((g) => completionMap[g.id] == true);
  if (allCoreCompleted) return DayCompletionState.completed;

  return DayCompletionState.partial;
}
