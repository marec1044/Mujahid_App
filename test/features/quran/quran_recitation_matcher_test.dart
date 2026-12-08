import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/quran/data/services/quran_recitation_matcher.dart';

void main() {
  test('matches a recited phrase without diacritics to its Quran text', () {
    final match = QuranRecitationMatcher.compare(
      'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
      'الحمد لله رب العالمين',
    );

    expect(match, isNotNull);
    expect(match!.exact, isTrue);
    expect(match.mismatchedWordIndexes, isEmpty);
    expect(match.startIndex, 0);
    expect(match.matchedLength, 4);
  });

  test('marks a likely misspoken word in the matched phrase only', () {
    final match = QuranRecitationMatcher.compare(
      'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ الرَّحْمَٰنِ',
      'الحمد لله ملك العالمين',
    );

    expect(match, isNotNull);
    expect(match!.exact, isFalse);
    expect(match.mismatchedWordIndexes, contains(2));
    expect(match.mismatchedWordIndexes, isNot(contains(4)));
  });

  test('matches a phrase from the middle of a verse', () {
    final match = QuranRecitationMatcher.compare(
      'ألف باء جيم دال هاء',
      'جيم دال',
    );

    expect(match, isNotNull);
    expect(match!.exact, isTrue);
    expect(match.startIndex, 2);
    expect(match.matchedLength, 2);
  });

  test('reports words that speech recognition added', () {
    final match = QuranRecitationMatcher.compare(
      'الحمد لله رب العالمين',
      'الحمد لله بحق رب العالمين',
    );

    expect(match, isNotNull);
    expect(match!.exact, isFalse);
    expect(match.extraRecognizedWords, 1);
  });
}
