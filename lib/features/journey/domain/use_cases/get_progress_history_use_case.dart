import '../entities/daily_progress.dart';
import '../repositories/journey_repository.dart';

class GetProgressHistory {
  const GetProgressHistory(this._repository);

  final JourneyRepository _repository;

  Future<List<DailyProgress>> call({required String journeyId}) {
    return _repository.getProgressHistory(journeyId);
  }
}
