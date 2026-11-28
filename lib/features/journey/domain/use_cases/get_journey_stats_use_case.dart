import '../repositories/journey_repository.dart';
import '../services/journey_stats_calculator.dart';

/// Result of computing journey stats: total days elapsed and current streak.
class JourneyStats {
  const JourneyStats({
    required this.totalDaysElapsed,
    required this.currentStreak,
  });

  /// Total days since journey start, inclusive (start day = day 1).
  final int totalDaysElapsed;

  /// Current consecutive-day streak (completed/partial days, most recent first).
  final int currentStreak;
}

class GetJourneyStats {
  const GetJourneyStats(this._repository);

  final JourneyRepository _repository;

  /// Computes [JourneyStats] for a journey: total days elapsed from start date
  /// and current streak from progress history.
  Future<JourneyStats> call({
    required String journeyId,
    required DateTime startDate,
  }) async {
    final history = await _repository.getProgressHistory(journeyId);

    return JourneyStats(
      totalDaysElapsed: calculateTotalDaysElapsed(startDate),
      currentStreak: calculateCurrentStreak(history),
    );
  }
}
