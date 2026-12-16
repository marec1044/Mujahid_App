import '../entities/routine_activity_type.dart';
import '../entities/routine_completion_event.dart';

abstract interface class RoutineEventRepository {
  Future<void> record(RoutineCompletionEvent event);

  Future<List<RoutineCompletionEvent>> load({
    RoutineActivityType? activityType,
    DateTime? since,
  });

  Future<void> purgeBefore(DateTime cutoff);
}
