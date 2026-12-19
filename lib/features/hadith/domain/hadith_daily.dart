/// Provides a deterministic daily Hadith selection based on the calendar date.
///
/// The index into the sorted hadith list is computed via FNV‑1a hashing of a
/// `yyyy‑MM‑dd` date key, mod [totalCount]. The same date always yields the
/// same Hadith; a new day produces a new selection.
///
/// Usage:
///   final index = dailyIndexOf(DateTime.now(), totalCount);
///   final hadith = hadiths[index];
int dailyIndexOf(DateTime date, int totalCount) {
  final key =
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  var h = 0x811c9dc5; // FNV‑1a offset basis
  for (final codeUnit in key.runes) {
    // Each rune is already a UTF-32 code point
    h ^= codeUnit;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h % totalCount;
}
