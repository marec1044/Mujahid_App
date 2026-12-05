import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/presentation/challenge_mock_data.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 5, 10, 30);

  setUp(() {
    setChallengeMockClock(() => fixedNow);
    resetChallengeMockState(startOffsetDays: null);
  });

  tearDown(() {
    setChallengeMockClock(null);
    resetChallengeMockState(startOffsetDays: null);
  });

  test('the committed preview default is null', () {
    expect(kChallengeMockStartOffsetDays, isNull);
  });

  test('a real start leaves all 150 task slots unchecked', () {
    expect(challengeMockHasStarted, isFalse);
    expect(challengeMockTotalTasksDone, 0);

    startChallengeMock();

    expect(challengeMockHasStarted, isTrue);
    expect(challengeMockCurrentDay, 1);
    expect(challengeMockElapsedDays, 0);
    expect(
      challengeMockTaskState.expand((day) => day).length,
      kChallengeTotalTaskSlots,
    );
    expect(
      challengeMockTaskState.expand((day) => day).every((done) => !done),
      isTrue,
    );
    expect(challengeMockTotalTasksDone, 0);
    expect(challengeMockTodayCompletedCount, 0);
    expect(challengeMockTodayPercent, 0);
  });

  test('day boundaries use calendar dates, not 24-hour durations', () {
    var now = DateTime(2026, 12, 5, 23, 59);
    setChallengeMockClock(() => now);
    resetChallengeMockState(startOffsetDays: 0, seedPastDays: false);

    expect(challengeMockElapsedDays, 0);
    expect(challengeMockCurrentDay, 1);

    now = DateTime(2026, 12, 6, 0, 0);
    expect(challengeMockElapsedDays, 1);
    expect(challengeMockCurrentDay, 2);

    now = DateTime(2026, 12, 6, 23, 59);
    expect(challengeMockCurrentDay, 2);

    now = DateTime(2026, 12, 7, 0, 1);
    expect(challengeMockElapsedDays, 2);
    expect(challengeMockCurrentDay, 3);
  });

  test('preview offsets map to the expected challenge day', () {
    resetChallengeMockState(startOffsetDays: 14, seedPastDays: false);
    expect(challengeMockCurrentDay, 15);
    expect(challengeMockCurrentDayIndex, 14);

    resetChallengeMockState(startOffsetDays: 29, seedPastDays: false);
    expect(challengeMockCurrentDay, 30);
    expect(challengeMockDay31Arrived, isFalse);
    expect(challengeMockCanEditToday, isTrue);

    resetChallengeMockState(startOffsetDays: 30, seedPastDays: false);
    expect(challengeMockCurrentDay, 30);
    expect(challengeMockDay31Arrived, isTrue);
    expect(challengeMockCanEditToday, isFalse);
  });

  test('only the current day is editable', () {
    resetChallengeMockState(startOffsetDays: 14, seedPastDays: false);

    expect(setChallengeMockTask(13, 0, true), isFalse);
    expect(setChallengeMockTask(15, 0, true), isFalse);
    expect(setChallengeMockTask(14, 0, true), isTrue);

    expect(challengeMockTaskState[14][0], isTrue);
    expect(challengeMockTaskState[13][0], isFalse);
    expect(challengeMockTaskState[15][0], isFalse);

    // Day 31 has arrived: even the last day is read-only.
    resetChallengeMockState(startOffsetDays: 30, seedPastDays: false);
    expect(setChallengeMockTask(29, 0, true), isFalse);
  });

  test('partial past days stay neutral and never count as complete', () {
    resetChallengeMockState(startOffsetDays: 4, seedPastDays: true);

    // The preview seeds three fully completed days and one partial day.
    expect(challengeMockDayCompletedCount(3), 3);
    expect(challengeMockIsDayFullyCompleted(3), isFalse);
    expect(challengeMockFullyCompletedDays, 3);
    expect(challengeMockTotalTasksDone, 18);
    expect(challengeMockLongestFullStreak, 3);

    // Today (Day 5) is untouched.
    expect(challengeMockCurrentDay, 5);
    expect(challengeMockTodayCompletedCount, 0);
  });

  test('completion is available at 5/5 on day 30 or when day 31 arrives', () {
    resetChallengeMockState(startOffsetDays: 29, seedPastDays: false);
    expect(challengeMockIsComplete, isFalse);

    for (var task = 0; task < kChallengeTasksPerDay; task++) {
      expect(setChallengeMockTask(29, task, true), isTrue);
    }

    expect(challengeMockDay30FullyCompleted, isTrue);
    expect(challengeMockIsComplete, isTrue);
    expect(challengeMockCanEditToday, isTrue);

    // Undoing one task removes completion again; no forced navigation state.
    expect(setChallengeMockTask(29, 0, false), isTrue);
    expect(challengeMockIsComplete, isFalse);

    resetChallengeMockState(startOffsetDays: 30, seedPastDays: false);
    expect(challengeMockDay30FullyCompleted, isFalse);
    expect(challengeMockIsComplete, isTrue);
  });

  test('day 30 completion does not count before day 30 arrives', () {
    resetChallengeMockState(startOffsetDays: 14, seedPastDays: false);
    challengeMockTaskState[29].fillRange(0, kChallengeTasksPerDay, true);

    expect(challengeMockDay30FullyCompleted, isFalse);
    expect(challengeMockIsComplete, isFalse);
  });

  test('completion stats are derived from the shared task state', () {
    resetChallengeMockState(startOffsetDays: 30, seedPastDays: true);

    final expectedCompletedDays = List.generate(
      kChallengeDayCount,
      challengeMockIsDayFullyCompleted,
    ).where((done) => done).length;
    final expectedTasks = challengeMockTaskState
        .expand((day) => day)
        .where((done) => done)
        .length;

    var longest = 0;
    var current = 0;
    for (var day = 0; day < kChallengeDayCount; day++) {
      if (challengeMockIsDayFullyCompleted(day)) {
        current++;
        if (current > longest) longest = current;
      } else {
        current = 0;
      }
    }

    expect(challengeMockFullyCompletedDays, expectedCompletedDays);
    expect(challengeMockTotalTasksDone, expectedTasks);
    expect(challengeMockLongestFullStreak, longest);
    expect(challengeMockFullyCompletedDays, greaterThan(0));
    expect(challengeMockTotalTasksDone, greaterThan(0));
    expect(challengeMockLongestFullStreak, greaterThan(1));
  });

  test('Arabic-Indic digits are used consistently', () {
    expect(toArabicDigits(0), '٠');
    expect(toArabicDigits(7), '٧');
    expect(toArabicDigits(30), '٣٠');
    expect(toArabicDigits(150), '١٥٠');
    expect(toArabicDigits('١٠٠٪'), '١٠٠٪');
  });
}
