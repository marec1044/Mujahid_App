import 'package:drift/drift.dart';

/// Local-only completed worship events used by the routine learner.
///
/// This table intentionally stores metadata, not worship text or content.
class RoutineEvents extends Table {
  TextColumn get id => text()();
  TextColumn get activityType => text().named('activityType')();
  TextColumn get activityKey => text().named('activityKey')();
  DateTimeColumn get occurredAt => dateTime().named('occurredAt')();
  IntColumn get durationSeconds =>
      integer().named('durationSeconds').nullable()();
  IntColumn get count => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
