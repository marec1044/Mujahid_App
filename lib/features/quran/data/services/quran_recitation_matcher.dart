/// Compares a speech-recognition phrase with a local Quran verse.
///
/// This is a best-effort reading aid. It does not assess tajwid or claim that
/// a difference is definitely a recitation error.
class QuranRecitationMatch {
  const QuranRecitationMatch({
    required this.targetWords,
    required this.mismatchedWordIndexes,
    required this.extraRecognizedWords,
    required this.distance,
    required this.startIndex,
    required this.matchedLength,
  });

  final List<String> targetWords;
  final Set<int> mismatchedWordIndexes;
  final int extraRecognizedWords;
  final int distance;
  final int startIndex;
  final int matchedLength;

  bool get exact => distance == 0 && extraRecognizedWords == 0;
}

class QuranRecitationMatcher {
  const QuranRecitationMatcher._();

  static QuranRecitationMatch? compare(String verse, String recognized) {
    final words = verse.trim().split(RegExp(r'\s+'));
    final expected = words.map(_normalize).toList(growable: false);
    final actual = recognized
        .trim()
        .split(RegExp(r'\s+'))
        .map(_normalize)
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (expected.isEmpty || actual.isEmpty) return null;

    var bestCost = 1 << 30;
    var bestStart = 0;
    var bestLength = 0;
    var bestMatrix = <List<int>>[];
    final minLength = (actual.length - 2).clamp(1, expected.length);
    final maxLength = (actual.length + 2).clamp(1, expected.length);

    for (var length = minLength; length <= maxLength; length++) {
      for (var start = 0; start + length <= expected.length; start++) {
        final matrix = _distanceMatrix(
          expected.sublist(start, start + length),
          actual,
        );
        final cost = matrix[length][actual.length];
        if (cost < bestCost) {
          bestCost = cost;
          bestStart = start;
          bestLength = length;
          bestMatrix = matrix;
        }
      }
    }

    final mismatches = <int>{};
    var extraWords = 0;
    var i = bestLength;
    var j = actual.length;
    while (i > 0 || j > 0) {
      if (i > 0 &&
          j > 0 &&
          expected[bestStart + i - 1] == actual[j - 1] &&
          bestMatrix[i][j] == bestMatrix[i - 1][j - 1]) {
        i--;
        j--;
      } else if (i > 0 &&
          j > 0 &&
          bestMatrix[i][j] == bestMatrix[i - 1][j - 1] + 1) {
        mismatches.add(bestStart + i - 1);
        i--;
        j--;
      } else if (i > 0 && bestMatrix[i][j] == bestMatrix[i - 1][j] + 1) {
        mismatches.add(bestStart + i - 1);
        i--;
      } else if (j > 0) {
        extraWords++;
        j--;
      } else {
        break;
      }
    }

    return QuranRecitationMatch(
      targetWords: words,
      mismatchedWordIndexes: Set.unmodifiable(mismatches),
      extraRecognizedWords: extraWords,
      distance: bestCost,
      startIndex: bestStart,
      matchedLength: bestLength,
    );
  }

  static List<List<int>> _distanceMatrix(
    List<String> expected,
    List<String> actual,
  ) {
    final matrix = List.generate(
      expected.length + 1,
      (_) => List<int>.filled(actual.length + 1, 0),
    );
    for (var i = 0; i <= expected.length; i++) {
      matrix[i][0] = i;
    }
    for (var j = 0; j <= actual.length; j++) {
      matrix[0][j] = j;
    }
    for (var i = 1; i <= expected.length; i++) {
      for (var j = 1; j <= actual.length; j++) {
        final substitution = expected[i - 1] == actual[j - 1] ? 0 : 1;
        matrix[i][j] = [
          matrix[i - 1][j] + 1,
          matrix[i][j - 1] + 1,
          matrix[i - 1][j - 1] + substitution,
        ].reduce((left, right) => left < right ? left : right);
      }
    }
    return matrix;
  }

  static String _normalize(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'[^\u0621-\u064A]'), '');
}
