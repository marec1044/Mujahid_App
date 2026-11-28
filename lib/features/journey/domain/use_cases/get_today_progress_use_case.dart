import '../entities/daily_progress.dart';
import '../repositories/journey_repository.dart';

class GetTodayProgress {
  const GetTodayProgress(this._repository);

  final JourneyRepository _repository;

  Future<DailyProgress?> call({required String journeyId}) {
    return _repository.getTodayProgress(journeyId);
  }
}
