import '../../../../core/database/app_database.dart';
import '../../data/repositories/drift_routine_event_repository.dart';
import '../entities/routine_activity_type.dart';
import '../entities/routine_completion_event.dart';
import '../repositories/routine_event_repository.dart';

class RecordRoutineCompletion {
  RecordRoutineCompletion({RoutineEventRepository? repository})
    : _repository = repository;

  RoutineEventRepository? _repository;

  RoutineEventRepository get _events => _repository ??=
      DriftRoutineEventRepository(database: AppDatabase.instance);

  Future<void> adhkarSession({
    required String sessionId,
    required String categoryId,
    required DateTime occurredAt,
    int? durationSeconds,
  }) => _events.record(
    RoutineCompletionEvent(
      id: sessionId,
      activityType: RoutineActivityType.adhkar,
      activityKey: categoryId,
      occurredAt: occurredAt,
      durationSeconds: durationSeconds,
    ),
  );

  Future<void> tasbihSession({
    required String sessionId,
    required DateTime occurredAt,
    required int count,
  }) => _events.record(
    RoutineCompletionEvent(
      id: sessionId,
      activityType: RoutineActivityType.tasbih,
      activityKey: 'tasbih',
      occurredAt: occurredAt,
      count: count,
    ),
  );

  /// Records a completed Quran wird for the local routine learner.
  Future<void> quranSession({
    required String sessionId,
    required String activityKey,
    required DateTime occurredAt,
    int? count,
    int? durationSeconds,
  }) => _events.record(
    RoutineCompletionEvent(
      id: sessionId,
      activityType: RoutineActivityType.quran,
      activityKey: activityKey,
      occurredAt: occurredAt,
      count: count,
      durationSeconds: durationSeconds,
    ),
  );
}
