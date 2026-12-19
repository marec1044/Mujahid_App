import '../entities/hadith.dart';

abstract interface class HadithRepository {
  /// Returns hadiths in canonical order (book_id, number).
  ///
  /// Callers may paginate using [limit] / [offset].
  Future<List<Hadith>> getHadiths({int limit = 20, int offset = 0});

  /// Returns the Hadith with the given [id] (format "bookId:number", e.g. "bukhari:1").
  Future<Hadith?> getHadith(String id);

  /// Returns the Hadith that falls on the given [date] using deterministic FNV‑1a selection.
  Future<Hadith> getDailyHadith(DateTime date);

  /// Returns the list of available book identifiers with their display names.
  Future<List<HadithBook>> getBooks();

  /// Returns the total number of hadiths in the collection.
  Future<int> getCount();

  /// Full‑text search across the hadith collection.
  ///
  /// Returns up to [limit] results starting at [offset].
  Future<List<Hadith>> search(String query, {int limit = 20, int offset = 0});
}
