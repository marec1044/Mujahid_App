import '../entities/battle_type.dart';
import '../entities/daily_progress.dart';
import '../entities/journey.dart';

abstract interface class JourneyRepository {
  Future<Journey?> getActiveJourney();

  Future<Journey> startJourney(BattleType battleType);

  Future<DailyProgress?> getTodayProgress(String journeyId);

  Future<void> toggleGoalCompletion(
    String journeyId,
    String goalId,
    bool isCompleted,
  );

  Future<List<DailyProgress>> getProgressHistory(String journeyId);

  Stream<Journey?> watchActiveJourney();
}
