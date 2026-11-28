import '../entities/journey.dart';
import '../repositories/journey_repository.dart';

class WatchActiveJourney {
  const WatchActiveJourney(this._repository);

  final JourneyRepository _repository;

  Stream<Journey?> call() {
    return _repository.watchActiveJourney();
  }
}
