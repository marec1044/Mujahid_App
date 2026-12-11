import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/domain/challenge_constants.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';
import 'package:mujahid/features/challenge/domain/services/challenge_derived.dart';

DateTime _at(int year, int month, int day, [int hour = 12]) =>
    DateTime(year, month, day, hour);

ChallengeClock _clockAt(DateTime value) =>
    () => value;

List<TaskRecord> _fullDay(int dayIndex, {int count = 5}) => [
  for (final task in ChallengeTask.values.take(count))
    TaskRecord(dayIndex: dayIndex, task: task, done: true),
];

void main() {
  group('calendar day boundaries', () {
    test('start date is day 1 with zero elapsed days', () {
      final start = _at(2026, 12, 5);
      final clock = _clockAt(_at(2026, 12, 5, 23));
      expect(challengeElapsedDays(start, clock), 0);
      expect(challengeCurrentDay(start, clock), 1);
    });

    test('advances at local midnight, not after 24 hours', () {
      final start = _at(2026, 12, 5, 23);
      final clock = _clockAt(_at(2026, 12, 6, 0));
      expect(challengeElapsedDays(start, clock), 1);
      expect(challengeCurrentDay(start, clock), 2);
    });

    test('same local date stays day 1 even after 23 hours', () {
      final start = _at(2026, 12, 5, 0);
      final clock = _clockAt(_at(2026, 12, 5, 23));
      expect(challengeElapsedDays(start, clock), 0);
      expect(challengeCurrentDay(start, clock), 1);
    });

    test('day 15, day 30 and day 31 offsets', () {
      final start = _at(2026, 12, 5);
      expect(challengeCurrentDay(start, _clockAt(_at(2026, 12, 19))), 15);
      expect(challengeCurrentDay(start, _clockAt(_at(2027, 1, 3))), 30);
      // Day 31 arrived: display stays on day 30.
      expect(challengeCurrentDay(start, _clockAt(_at(2027, 1, 4))), 30);
      expect(challengeDay31Arrived(start, _clockAt(_at(2027, 1, 4))), isTrue);
      expect(challengeDay31Arrived(start, _clockAt(_at(2027, 1, 3))), isFalse);
    });

    test('day 31 begins exactly at midnight', () {
      final start = _at(2026, 12, 5);
      expect(
        challengeDay31Arrived(start, _clockAt(_at(2027, 1, 3, 23))),
        isFalse,
      );
      expect(
        challengeDay31Arrived(start, _clockAt(_at(2027, 1, 4, 0))),
        isTrue,
      );
    });

    test('editing is allowed through day 30 but not day 31', () {
      final start = _at(2026, 12, 5);
      expect(challengeCanEditToday(start, _clockAt(_at(2026, 12, 5))), isTrue);
      expect(challengeCanEditToday(start, _clockAt(_at(2027, 1, 3))), isTrue);
      expect(challengeCanEditToday(start, _clockAt(_at(2027, 1, 4))), isFalse);
      expect(challengeCanEditToday(start, _clockAt(_at(2026, 12, 4))), isFalse);
    });
  });

  group('today values', () {
    final start = _at(2026, 12, 5);
    final clock = _clockAt(_at(2026, 12, 7)); // day 3

    test('count and percentage use only the current day', () {
      final records = [
        ..._fullDay(2),
        ..._fullDay(3, count: 3),
        ..._fullDay(4, count: 1),
      ];
      expect(challengeTodayTaskCount(start, records, clock), 3);
      expect(challengeTodayPercent(start, records, clock), 60);
    });

    test('an empty day shows zero', () {
      expect(challengeTodayTaskCount(start, const [], clock), 0);
      expect(challengeTodayPercent(start, const [], clock), 0);
    });

    test('day 31 still reports the final day values', () {
      final day31 = _clockAt(_at(2027, 1, 4));
      final records = _fullDay(30);
      expect(challengeTodayTaskCount(start, records, day31), 5);
      expect(challengeTodayPercent(start, records, day31), 100);
    });
  });

  group('overall progress', () {
    test('empty challenge is zero', () {
      expect(challengeTotalTasksDone(const []), 0);
      expect(challengeOverallProgress(const []), 0);
      expect(challengeOverallPercent(const []), 0);
    });

    test('three done slots are 3 of 150', () {
      final records = _fullDay(1, count: 3);
      expect(challengeTotalTasksDone(records), 3);
      expect(challengeOverallProgress(records), closeTo(0.02, 0.0001));
      expect(challengeOverallPercent(records), 2);
    });

    test('all 150 slots done is full progress', () {
      final records = [
        for (var day = 1; day <= kChallengeDayCount; day++) ..._fullDay(day),
      ];
      expect(challengeTotalTasksDone(records), 150);
      expect(challengeOverallProgress(records), 1);
      expect(challengeOverallPercent(records), 100);
    });

    test('unchecked and duplicate records do not count twice', () {
      final records = [
        TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: true),
        TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: false),
        TaskRecord(dayIndex: 1, task: ChallengeTask.quran, done: false),
      ];
      // The later explicit change wins; the unchecked task is not done.
      expect(challengeTotalTasksDone(records), 0);
      expect(challengeDayTaskCount(records, 1), 0);
    });

    test('out-of-range day indexes are ignored', () {
      final records = [
        TaskRecord(dayIndex: 0, task: ChallengeTask.prayer, done: true),
        TaskRecord(dayIndex: 31, task: ChallengeTask.quran, done: true),
        TaskRecord(dayIndex: 1, task: ChallengeTask.azkar, done: true),
      ];
      expect(challengeTotalTasksDone(records), 1);
      expect(challengeDayTaskCount(records, 0), 0);
      expect(challengeDayTaskCount(records, 31), 0);
    });
  });

  group('fully completed days and streak', () {
    test('partial days do not count', () {
      final records = [
        ..._fullDay(1),
        ..._fullDay(2, count: 4),
        ..._fullDay(3),
      ];
      expect(challengeDayFullyCompleted(records, 1), isTrue);
      expect(challengeDayFullyCompleted(records, 2), isFalse);
      expect(challengeFullyCompletedDays(records), 2);
      expect(challengeLongestFullStreak(records), 1);
    });

    test('a skipped day breaks the streak but not the total', () {
      final records = [
        ..._fullDay(1),
        ..._fullDay(2),
        // day 3 skipped
        ..._fullDay(4),
        ..._fullDay(5),
        ..._fullDay(6),
      ];
      expect(challengeFullyCompletedDays(records), 5);
      expect(challengeLongestFullStreak(records), 3);
    });

    test('the longest run can be anywhere in the month', () {
      final records = [
        ..._fullDay(1),
        ..._fullDay(2),
        ..._fullDay(3),
        ..._fullDay(4),
        ..._fullDay(8),
        ..._fullDay(9),
      ];
      expect(challengeLongestFullStreak(records), 4);
    });

    test('all 30 full days is a streak of 30', () {
      final records = [
        for (var day = 1; day <= kChallengeDayCount; day++) ..._fullDay(day),
      ];
      expect(challengeFullyCompletedDays(records), 30);
      expect(challengeLongestFullStreak(records), 30);
    });

    test('explicit unchecked records leave the day incomplete', () {
      final records = [
        ..._fullDay(1),
        TaskRecord(dayIndex: 2, task: ChallengeTask.prayer, done: true),
        TaskRecord(dayIndex: 2, task: ChallengeTask.prayer, done: false),
      ];
      expect(challengeDayFullyCompleted(records, 2), isFalse);
    });
  });

  group('completion availability', () {
    final start = _at(2026, 12, 5);

    test('day 30 5/5 completes once day 30 has arrived', () {
      final day30 = _clockAt(_at(2027, 1, 3));
      final records = _fullDay(30);
      expect(challengeDay30FullyCompleted(start, records, day30), isTrue);
      expect(challengeIsComplete(start, records, day30), isTrue);
    });

    test('day 30 4/5 is not complete', () {
      final day30 = _clockAt(_at(2027, 1, 3));
      final records = _fullDay(30, count: 4);
      expect(challengeDay30FullyCompleted(start, records, day30), isFalse);
      expect(challengeIsComplete(start, records, day30), isFalse);
    });

    test('day 30 5/5 before day 30 is not reachable', () {
      final day15 = _clockAt(_at(2026, 12, 19));
      final records = _fullDay(30);
      expect(challengeDay30FullyCompleted(start, records, day15), isFalse);
      expect(challengeIsComplete(start, records, day15), isFalse);
    });

    test('day 30 partial but day 31 arrived is complete', () {
      final day31 = _clockAt(_at(2027, 1, 4));
      final records = _fullDay(30, count: 2);
      expect(challengeDay30FullyCompleted(start, records, day31), isFalse);
      expect(challengeIsComplete(start, records, day31), isTrue);
    });

    test('day 31 arrival alone completes an empty run', () {
      final day31 = _clockAt(_at(2027, 1, 4));
      expect(challengeIsComplete(start, const [], day31), isTrue);
    });
  });
}
