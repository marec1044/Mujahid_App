import 'day_completion_state.dart';
import 'goal_completion.dart';

class DailyProgress {
  const DailyProgress({
    required this.journeyId,
    required this.date,
    required this.goalCompletions,
    required this.state,
  });

  final String journeyId;
  final DateTime date;
  final List<GoalCompletion> goalCompletions;
  final DayCompletionState state;
}
