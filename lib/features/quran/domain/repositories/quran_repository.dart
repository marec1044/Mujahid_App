import '../entities/quran_ayah.dart';
import '../entities/quran_surah.dart';

/// Read-only access to the bundled offline Quran content.
///
/// Implemented by the data layer over the shared Drift database
/// (`DriftQuranRepository`). Screens and state holders must depend on this
/// interface instead of the Drift tables or the JSON asset.
///
/// [QuranLoader] imports the content during app bootstrap. If the import has
/// not run (or failed), reads return empty results instead of throwing.
abstract interface class QuranRepository {
  /// Returns every surah in the bundled dataset (114 entries).
  ///
  /// The current implementation does not apply an explicit `ORDER BY`, so
  /// callers must not rely on a specific order. Sort by [QuranSurah.number]
  /// when the screen needs canonical Mushaf order.
  Future<List<QuranSurah>> getSurahs();

  /// Returns the surah whose 1-based [number] matches, or `null` when no such
  /// surah exists.
  Future<QuranSurah?> getSurah(int number);

  /// Returns the ayahs of [surahNumber] in **ascending ayah-number order**.
  ///
  /// [limit], when provided, caps the number of returned ayahs after ordering
  /// and must be non-negative. An unknown surah returns an empty list; this
  /// method does not throw for missing data.
  Future<List<QuranAyah>> getAyahs(int surahNumber, {int? limit});
}
