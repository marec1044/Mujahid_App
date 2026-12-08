/// A surah of the bundled offline Quran dataset.
class QuranSurah {
  const QuranSurah({
    required this.number,
    required this.name,
    required this.type,
  });

  /// 1-based surah number, matching the source dataset.
  final int number;

  /// Arabic surah name, e.g. «الفاتحة».
  final String name;

  /// Revelation type: «meccan» or «medinan».
  final String type;
}
