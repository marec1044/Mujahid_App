import 'package:drift/drift.dart';

/// One ayah of the bundled offline Quran dataset.
///
/// The composite primary key is the source identity: the surah id plus the
/// ayah number inside that surah. Navigation metadata (page, juz, rub id and
/// sajdah marker) is stored beside the text; it is nullable until a verified
/// mapping is imported, so the text foundation does not depend on it.
class QuranAyahs extends Table {
  IntColumn get surahId => integer()();
  IntColumn get number => integer()();
  TextColumn get content => text().named('text')();
  IntColumn get page => integer().nullable()();
  IntColumn get juz => integer().nullable()();
  IntColumn get rubId => integer().nullable()();
  BoolColumn get sajda => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {surahId, number};
}
