import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/routine_activity_type.dart';
import '../../domain/entities/routine_completion_event.dart';
import '../../domain/repositories/routine_event_repository.dart';

class DriftRoutineEventRepository implements RoutineEventRepository {
  DriftRoutineEventRepository({required this.database});

  factory DriftRoutineEventRepository.defaultInstance() =>
      DriftRoutineEventRepository(database: AppDatabase.instance);

  final AppDatabase database;

  @override
  Future<void> record(RoutineCompletionEvent event) async {
    await database
        .into(database.routineEvents)
        .insertOnConflictUpdate(
          RoutineEventsCompanion.insert(
            id: event.id,
            activityType: event.activityType.value,
            activityKey: event.activityKey,
            occurredAt: event.occurredAt,
            durationSeconds: Value(event.durationSeconds),
            count: Value(event.count),
          ),
        );
  }

  @override
  Future<List<RoutineCompletionEvent>> load({
    RoutineActivityType? activityType,
    DateTime? since,
  }) async {
    final query = database.select(database.routineEvents)
      ..orderBy([(row) => OrderingTerm.desc(row.occurredAt)]);
    if (activityType != null) {
      query.where((row) => row.activityType.equals(activityType.value));
    }
    if (since != null) {
      query.where((row) => row.occurredAt.isBiggerOrEqualValue(since));
    }
    final rows = await query.get();
    return [
      for (final row in rows)
        if (RoutineActivityType.fromValue(row.activityType) case final type?)
          RoutineCompletionEvent(
            id: row.id,
            activityType: type,
            activityKey: row.activityKey,
            occurredAt: row.occurredAt,
            durationSeconds: row.durationSeconds,
            count: row.count,
          ),
    ];
  }

  @override
  Future<void> purgeBefore(DateTime cutoff) async {
    await (database.delete(
      database.routineEvents,
    )..where((row) => row.occurredAt.isSmallerThanValue(cutoff))).go();
  }
}
