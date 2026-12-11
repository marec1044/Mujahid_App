import 'package:drift/drift.dart';

/// A surah of the bundled offline Quran dataset.
///
/// The primary key is the 1-based surah number, which is also the stable id
/// used by the source dataset and future navigation.
class QuranSurahs extends Table {
  IntColumn get number => integer()();
  TextColumn get name => text()();
  TextColumn get type => text()();

  @override
  Set<Column> get primaryKey => {number};
}
