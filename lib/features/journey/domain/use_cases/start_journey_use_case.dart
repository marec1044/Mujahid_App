import '../entities/battle_type.dart';
import '../entities/journey.dart';
import '../repositories/journey_repository.dart';

class StartJourney {
  const StartJourney(this._repository);

  final JourneyRepository _repository;

  Future<Journey> call({required BattleType battleType}) {
    return _repository.startJourney(battleType);
  }
}
