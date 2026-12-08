import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart' as db;
import '../../domain/entities/quran_ayah.dart';
import '../../domain/entities/quran_surah.dart';
import '../../domain/repositories/quran_repository.dart';

/// Drift implementation of [QuranRepository] over the shared local database.
///
/// Reads the `quran_surahs` and `quran_ayahs` tables populated by
/// [QuranLoader]. The class only reads: it never writes nor triggers an import,
/// and it holds no caches or streams.
class DriftQuranRepository implements QuranRepository {
  /// Creates a repository over [database].
  ///
  /// Production passes `AppDatabase.instance`; tests pass
  /// `AppDatabase.inMemory()` after running the loader. The instance is cheap
  /// and stateless, so creating one per screen is acceptable.
  DriftQuranRepository({required db.AppDatabase database}) : _db = database;

  final db.AppDatabase _db;

  /// Returns all rows of `quran_surahs` mapped to [QuranSurah].
  ///
  /// No `ORDER BY` is applied. SQLite returns insertion/rowid order, which is
  /// currently 1..114 because the loader inserts sequentially, but callers
  /// needing a guaranteed order must sort by [QuranSurah.number].
  @override
  Future<List<QuranSurah>> getSurahs() async {
    final rows = await _db.select(_db.quranSurahs).get();
    return [
      for (final row in rows)
        QuranSurah(number: row.number, name: row.name, type: row.type),
    ];
  }

  /// Returns the row whose `number` equals [number], or `null` if absent.
  @override
  Future<QuranSurah?> getSurah(int number) async {
    final rows =
        await (_db.select(_db.quranSurahs)
              ..where((table) => table.number.equals(number))
              ..limit(1))
            .get();
    if (rows.isEmpty) return null;
    final row = rows.single;
    return QuranSurah(number: row.number, name: row.name, type: row.type);
  }

  /// Returns the ayahs of [surahNumber] ordered by `number` **ascending**.
  ///
  /// Only rows with `surahId == surahNumber` are selected. [limit] is applied
  /// after the ordered fetch and must be non-negative; an unknown surah yields
  /// an empty list. Navigation fields are mapped as-is, which means `page`,
  /// `juz` and `rubId` are currently `null` because the bundled asset does not
  /// provide that mapping yet; `sajda` defaults to `false`.
  @override
  Future<List<QuranAyah>> getAyahs(int surahNumber, {int? limit}) async {
    final query = _db.select(_db.quranAyahs)
      ..where((table) => table.surahId.equals(surahNumber))
      ..orderBy([(table) => OrderingTerm.asc(table.number)]);
    var rows = await query.get();
    if (limit != null && rows.length > limit) {
      rows = rows.take(limit).toList();
    }
    return [
      for (final row in rows)
        QuranAyah(
          surahNumber: row.surahId,
          number: row.number,
          text: row.content,
          page: row.page,
          juz: row.juz,
          rubId: row.rubId,
          sajda: row.sajda,
        ),
    ];
  }
}
