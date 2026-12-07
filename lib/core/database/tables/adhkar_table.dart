import 'package:drift/drift.dart';

/// Read-only Adhkar content loaded from `assets/data/adhkar.json`.
///
/// `virtue` is optional; null means the source did not provide one.
class Adhkar extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  TextColumn get content => text().named('text')();
  IntColumn get repeatCount => integer().named('repeatCount')();
  TextColumn get source => text()();
  TextColumn get virtue => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
