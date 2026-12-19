import '../../../../shared/utils/arabic_digits.dart';

/// Represents a single Hadith from the bundled collection.
class HadithGrade {
  /// The name of the scholar who graded this hadith (e.g. "Al-Albani").
  final String name;
  /// The grade assigned (e.g. "Hasan Sahih", "Sahih", "Da'if").
  final String grade;

  const HadithGrade({
    required this.name,
    required this.grade,
  });
}

/// A Hadith book/s collection identifier.
class HadithBook {
  /// The machine‑readable book id (e.g. "bukhari", "muslim", "abudawud").
  final String id;
  /// The display name in Arabic (e.g. "صحيح البخاري").
  final String name;

  const HadithBook({
    required this.id,
    required this.name,
  });
}

/// A Hadith entity with its reference, text, and optional grades.
class Hadith {
  /// Unique identifier composed as "bookId:number" (e.g. "bukhari:1").
  final String id;
  /// The book this Hadith belongs to.
  final HadithBook book;
  /// The hadith number within its book.
  final int number;
  /// The Arabic text (matn) of the Hadith.
  final String text;
  /// Optional list of grades; may be empty or null if the book has no grades.
  final List<HadithGrade>? grades;

  const Hadith({
    required this.id,
    required this.book,
    required this.number,
    required this.text,
    this.grades,
  });

  /// Human‑readable source string, e.g. "صحيح البخاري • ٦٤٠٦".
  String get source =>
      '${book.name} ${arabicDigits(number)}';

  /// Convenience: return the grades as a list of "name – grade" strings.
  List<String> get gradeStrings =>
      grades?.map((g) => '${g.name} ${g.grade}').toList() ?? [];
}
