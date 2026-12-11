import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';

DayAnswer _answer(DateTime date, DayAnswerValue value) =>
    DayAnswer(date: date, answer: value);

List<DayAnswer> _run(DateTime start, DateTime end, DayAnswerValue value) {
  final answers = <DayAnswer>[];
  var cursor = journeyDateOnly(start);
  final last = journeyDateOnly(end);
  while (!cursor.isAfter(last)) {
    answers.add(_answer(cursor, value));
    cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
  }
  return answers;
}

void main() {
  final now = DateTime(2026, 12, 5, 12);
  JourneyClock clock() =>
      () => now;

  group('elapsed days and day number', () {
    test('start date has elapsed 0 and is day 1', () {
      final start = DateTime(2026, 12, 5);
      expect(journeyElapsedDays(start, clock()), 0);
      expect(journeyCurrentDayNumber(start, clock()), 1);
    });

    test('fourteen days later is day 15', () {
      final start = DateTime(2026, 11, 21);
      expect(journeyElapsedDays(start, clock()), 14);
      expect(journeyCurrentDayNumber(start, clock()), 15);
    });

    test('midnight boundary advances exactly one day', () {
      final start = DateTime(2026, 12, 5);
      final before = DateTime(2026, 12, 5, 23, 59, 59);
      final after = DateTime(2026, 12, 6, 0, 0, 0);

      expect(journeyElapsedDays(start, () => before), 0);
      expect(journeyElapsedDays(start, () => after), 1);
      expect(journeyCurrentDayNumber(start, () => after), 2);
    });
  });

  group('total completed days', () {
    test('counts only completed answers', () {
      final answers = [
        _answer(DateTime(2026, 12, 1), DayAnswerValue.completed),
        _answer(DateTime(2026, 12, 2), DayAnswerValue.missed),
        _answer(DateTime(2026, 12, 3), DayAnswerValue.completed),
      ];
      expect(journeyTotalCompletedDays(answers), 2);
    });

    test('all missed is zero', () {
      final answers = _run(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 5),
        DayAnswerValue.missed,
      );
      expect(journeyTotalCompletedDays(answers), 0);
    });
  });

  group('progress total days', () {
    test('first day unanswered has a total of zero', () {
      expect(
        journeyProgressTotalDays(
          startDate: DateTime(2026, 12, 5),
          answers: const [],
          clock: clock(),
        ),
        0,
      );
    });

    test('first day answered yes has a total of one', () {
      expect(
        journeyProgressTotalDays(
          startDate: DateTime(2026, 12, 5),
          answers: [_answer(now, DayAnswerValue.completed)],
          clock: clock(),
        ),
        1,
      );
    });

    test('first day answered no has a total of one', () {
      expect(
        journeyProgressTotalDays(
          startDate: DateTime(2026, 12, 5),
          answers: [_answer(now, DayAnswerValue.missed)],
          clock: clock(),
        ),
        1,
      );
    });

    test('past days count and a pending today is excluded', () {
      final start = DateTime(2026, 12, 1);
      final past = _run(start, DateTime(2026, 12, 4), DayAnswerValue.completed);
      expect(
        journeyProgressTotalDays(
          startDate: start,
          answers: past,
          clock: clock(),
        ),
        4,
      );
    });

    test('an answered today is included', () {
      final start = DateTime(2026, 12, 1);
      final answers = _run(
        start,
        DateTime(2026, 12, 5),
        DayAnswerValue.completed,
      );
      expect(
        journeyProgressTotalDays(
          startDate: start,
          answers: answers,
          clock: clock(),
        ),
        5,
      );
    });
  });

  group('derived day state', () {
    test('first day without an answer is pending', () {
      expect(
        journeyDayStateForDate(date: now, clock: clock(), answers: const []),
        JourneyDayState.pending,
      );
    });

    test('future dates stay future without storage', () {
      expect(
        journeyDayStateForDate(
          date: DateTime(2026, 12, 6),
          clock: clock(),
          answers: const [],
        ),
        JourneyDayState.future,
      );
    });

    test('unrecorded past dates are missed', () {
      expect(
        journeyDayStateForDate(
          date: DateTime(2026, 12, 4),
          clock: clock(),
          answers: const [],
        ),
        JourneyDayState.missed,
      );
    });

    test('stored answers win for past and today', () {
      final answers = [
        _answer(DateTime(2026, 12, 4), DayAnswerValue.completed),
        _answer(DateTime(2026, 12, 5), DayAnswerValue.missed),
      ];
      expect(
        journeyDayStateForDate(
          date: DateTime(2026, 12, 4),
          clock: clock(),
          answers: answers,
        ),
        JourneyDayState.completed,
      );
      expect(
        journeyDayStateForDate(
          date: DateTime(2026, 12, 5),
          clock: clock(),
          answers: answers,
        ),
        JourneyDayState.missed,
      );
    });
  });

  group('current streak', () {
    test('empty history is zero', () {
      expect(journeyCurrentStreak(const [], clock()), 0);
    });

    test('first day pending is zero', () {
      expect(journeyCurrentStreak(const [], clock()), 0);
    });

    test('all missed is zero', () {
      final answers = _run(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 5),
        DayAnswerValue.missed,
      );
      expect(journeyCurrentStreak(answers, clock()), 0);
    });

    test('all completed through today counts every day', () {
      final answers = _run(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 5),
        DayAnswerValue.completed,
      );
      expect(journeyCurrentStreak(answers, clock()), 5);
    });

    test('pending today does not break yesterday run', () {
      final answers = _run(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 4),
        DayAnswerValue.completed,
      );
      expect(journeyCurrentStreak(answers, clock()), 4);
    });

    test('missed today ends the run at yesterday', () {
      final answers = [
        ..._run(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 4),
          DayAnswerValue.completed,
        ),
        _answer(DateTime(2026, 12, 5), DayAnswerValue.missed),
      ];
      expect(journeyCurrentStreak(answers, clock()), 4);
    });

    test('an unrecorded past day breaks the run', () {
      final answers = [
        ..._run(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 3),
          DayAnswerValue.completed,
        ),
        _answer(DateTime(2026, 12, 5), DayAnswerValue.completed),
      ];
      expect(journeyCurrentStreak(answers, clock()), 1);
    });

    test('midnight boundary keeps yesterday in the streak', () {
      final answers = [
        _answer(DateTime(2026, 12, 5), DayAnswerValue.completed),
      ];
      expect(
        journeyCurrentStreak(answers, () => DateTime(2026, 12, 6, 0, 0, 0)),
        1,
      );
    });
  });
}
