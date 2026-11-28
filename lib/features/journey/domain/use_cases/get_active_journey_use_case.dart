import '../entities/journey.dart';
import '../repositories/journey_repository.dart';

class GetActiveJourney {
  const GetActiveJourney(this._repository);

  final JourneyRepository _repository;

  Future<Journey?> call() {
    return _repository.getActiveJourney();
  }
}
