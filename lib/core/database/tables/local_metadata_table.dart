import 'package:drift/drift.dart';

/// Small key/value store for local content versions.
///
/// Kept separate from Drift's schema version so bundled content can be reloaded
/// without a database migration.
class LocalMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
