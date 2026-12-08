import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/data/repositories/challenge_debug_preview.dart';

void main() {
  group('debug preview guard', () {
    test('release builds always return null, even with a define', () {
      for (final offset in [-1, 0, 14, 29, 30, 31]) {
        expect(
          challengePreviewStartOffset(
            debugMode: false,
            configuredOffset: offset,
          ),
          isNull,
        );
      }
    });

    test('debug builds accept 0..30', () {
      for (var offset = 0; offset <= 30; offset++) {
        expect(
          challengePreviewStartOffset(
            debugMode: true,
            configuredOffset: offset,
          ),
          offset,
        );
      }
    });

    test('the unset default and out-of-range values are null', () {
      expect(
        challengePreviewStartOffset(debugMode: true, configuredOffset: -1),
        isNull,
      );
      expect(
        challengePreviewStartOffset(debugMode: true, configuredOffset: 31),
        isNull,
      );
    });

    test('this test build has no preview offset by default', () {
      expect(debugChallengePreviewStartOffset(), isNull);
    });
  });
}
