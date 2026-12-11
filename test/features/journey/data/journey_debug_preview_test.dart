import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/data/repositories/journey_debug_preview.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/entities/journey_status.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 5, 9, 30);
  JourneyClock fixedClock() =>
      () => fixedNow;

  group('debug preview guard', () {
    test('release builds always return null, even with a define', () {
      for (final offset in [-1, 0, 14, 29, 60, 61]) {
        expect(
          journeyPreviewStartOffset(debugMode: false, configuredOffset: offset),
          isNull,
        );
      }
    });

    test('debug builds accept 0..60', () {
      for (var offset = 0; offset <= 60; offset++) {
        expect(
          journeyPreviewStartOffset(debugMode: true, configuredOffset: offset),
          offset,
        );
      }
    });

    test('the unset default and out-of-range values are null', () {
      expect(
        journeyPreviewStartOffset(debugMode: true, configuredOffset: -1),
        isNull,
      );
      expect(
        journeyPreviewStartOffset(debugMode: true, configuredOffset: 61),
        isNull,
      );
    });

    test('this test build has no preview offset by default', () {
      expect(debugJourneyPreviewStartOffset(), isNull);
    });
  });

  group('seeding', () {
    test('the default seeds nothing', () async {
      final repository = createDebugJourneyRepository(
        clock: fixedClock(),
        configuredOffset: -1,
      );
      addTearDown(repository.dispose);

      expect(await repository.watchActiveJourney().first, isNull);
    });

    test('release builds seed nothing even with a value', () async {
      final repository = createDebugJourneyRepository(
        clock: fixedClock(),
        debugMode: false,
        configuredOffset: 14,
      );
      addTearDown(repository.dispose);

      expect(await repository.watchActiveJourney().first, isNull);
    });

    test('a defined value seeds N past days with today unanswered', () async {
      const offset = 14;
      final repository = createDebugJourneyRepository(
        clock: fixedClock(),
        debugMode: true,
        configuredOffset: offset,
      );
      addTearDown(repository.dispose);

      final journey = (await repository.watchActiveJourney().first)!;
      expect(journey.status, JourneyStatus.active);
      expect(journey.startDate, DateTime(2026, 11, 21));

      final answers = await repository.watchDayAnswers(journey.id).first;
      expect(answers, hasLength(offset));
      expect(answers.every((answer) => answer.date.isBefore(fixedNow)), isTrue);
      expect(answers.map((answer) => answer.date), [
        for (var day = 1; day <= offset; day++)
          DateTime(2026, 11, 21 + day - 1),
      ]);
      expect(
        journeyDayStateForDate(
          date: fixedNow,
          clock: fixedClock(),
          answers: answers,
        ),
        JourneyDayState.pending,
      );

      final completed = answers.where(
        (answer) => answer.answer == DayAnswerValue.completed,
      );
      final missed = answers.where(
        (answer) => answer.answer == DayAnswerValue.missed,
      );
      expect(completed, isNotEmpty);
      expect(missed, isNotEmpty);
      expect(missed.length, lessThan(answers.length));

      // The recent miss is day 12, which leaves a two-day streak before the
      // unanswered today.
      expect(
        answers.any(
          (answer) =>
              answer.date == DateTime(2026, 12, 2) &&
              answer.answer == DayAnswerValue.missed,
        ),
        isTrue,
      );
      expect(journeyCurrentStreak(answers, fixedClock()), 2);
    });

    test('the seeded mix is deterministic', () async {
      Future<List<String>> build() async {
        final repository = createDebugJourneyRepository(
          clock: fixedClock(),
          debugMode: true,
          configuredOffset: 29,
        );
        addTearDown(repository.dispose);
        final journey = (await repository.watchActiveJourney().first)!;
        final answers = await repository.watchDayAnswers(journey.id).first;
        return [
          for (final answer in answers)
            '${answer.date.toIso8601String()}:${answer.answer.name}',
        ];
      }

      expect(await build(), await build());
    });

    test('offset zero seeds an active journey with today unanswered', () async {
      final repository = createDebugJourneyRepository(
        clock: fixedClock(),
        debugMode: true,
        configuredOffset: 0,
      );
      addTearDown(repository.dispose);

      final journey = (await repository.watchActiveJourney().first)!;
      expect(journey.status, JourneyStatus.active);
      expect(journey.startDate, DateTime(2026, 12, 5));
      expect(await repository.watchDayAnswers(journey.id).first, isEmpty);
    });
  });
}
