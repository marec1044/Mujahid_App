/// One ayah of the bundled offline Quran dataset.
class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.number,
    required this.text,
    this.page,
    this.juz,
    this.rubId,
    this.sajda = false,
  });

  /// The surah this ayah belongs to (surah number).
  final int surahNumber;

  /// Ayah number inside the surah (Hafs numbering).
  final int number;

  /// The original Arabic text, verbatim from the source dataset.
  final String text;

  /// Mushaf page, when a verified mapping is available.
  final int? page;

  /// Juz, when a verified mapping is available.
  final int? juz;

  /// Rubʿ al-Hizb quarter (1–240), when a verified mapping is available.
  final int? rubId;

  /// Sajdah marker, when verified.
  final bool sajda;
}
