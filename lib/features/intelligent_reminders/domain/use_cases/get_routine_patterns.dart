import '../../data/repositories/drift_routine_event_repository.dart';
import '../entities/routine_pattern.dart';
import '../repositories/routine_event_repository.dart';
import 'learn_routine_patterns.dart';

class GetRoutinePatterns {
  GetRoutinePatterns({
    RoutineEventRepository? repository,
    this.learner = const LearnRoutinePatterns(),
  }) : _repository =
           repository ?? DriftRoutineEventRepository.defaultInstance();

  final RoutineEventRepository _repository;
  final LearnRoutinePatterns learner;

  Future<List<RoutinePattern>> call() async {
    final events = await _repository.load();
    return learner(events);
  }
}
