import 'dart:math' as math;

/// The five tasks shown on every day of the challenge, in this exact order.
/// This is the single source used by the Challenge UI.
const List<String> kChallengeTasks = [
  'الصلاة',
  'ورد القرآن',
  'أذكار',
  'عمل صالح',
  'مجاهدة شخصية',
];

/// TEMPORARY PREVIEW SWITCH — FOR MANUAL TESTING ONLY.
///
/// The committed default MUST remain `null` (not started). Change it locally to
/// preview a specific day, then revert to `null` before committing:
/// - `null` → not started
/// - `0`    → Day 1
/// - `14`   → Day 15
/// - `29`   → Day 30 (still in progress unless Day 30 is 5/5)
/// - `30`   → Day 31 has arrived; completion is available
///
/// This is a presentation-only placeholder and will be removed when Challenge
/// is wired to the repository/controller.
const int? kChallengeMockStartOffsetDays = null;

const int kChallengeDayCount = 30;
const int kChallengeTasksPerDay = 5;
const int kChallengeTotalTaskSlots = kChallengeDayCount * kChallengeTasksPerDay;

typedef ChallengeClock = DateTime Function();

ChallengeClock _challengeClock = DateTime.now;

/// TEMPORARY: injects a deterministic clock for tests. Pass `null` to restore
/// the real clock.
void setChallengeMockClock(ChallengeClock? clock) {
  _challengeClock = clock ?? DateTime.now;
}

DateTime? _challengeStartDate;
bool _challengeMockInitialized = false;

/// TEMPORARY: mutable in-memory task state for all 30 days.
///
/// Nothing is persisted. This is a placeholder for the Challenge repository
/// and must be replaced when real Challenge state is wired in.
final List<List<bool>> challengeMockTaskState = List.generate(
  kChallengeDayCount,
  (_) => List<bool>.filled(kChallengeTasksPerDay, false),
);

/// TEMPORARY: applies [kChallengeMockStartOffsetDays] once per app session.
///
/// Called by Challenge pages so the committed default (`null`) opens the
/// not-started state, while a local preview offset still takes effect. Explicit
/// [resetChallengeMockState] and [startChallengeMock] calls are never undone.
void ensureChallengeMockInitialized() {
  if (_challengeMockInitialized) return;
  resetChallengeMockState();
}

/// TEMPORARY: resets the mock challenge.
///
/// [startOffsetDays] is only for previews/tests. A real start uses
/// [startChallengeMock], which always starts today with every task unchecked.
/// Preview offsets greater than zero seed past days only, so the 30-day strip
/// and completion stats are meaningful; today always starts unchecked.
void resetChallengeMockState({
  int? startOffsetDays = kChallengeMockStartOffsetDays,
  bool seedPastDays = true,
}) {
  _challengeMockInitialized = true;

  for (final day in challengeMockTaskState) {
    day.fillRange(0, kChallengeTasksPerDay, false);
  }

  if (startOffsetDays == null) {
    _challengeStartDate = null;
    return;
  }

  final today = _dateOnly(_challengeClock());
  _challengeStartDate = DateTime(
    today.year,
    today.month,
    today.day - startOffsetDays,
  );

  if (seedPastDays && startOffsetDays > 0) {
    _seedPreviewPastDays(startOffsetDays);
  }
}

/// TEMPORARY: starts a real challenge today. Every one of the 150 task slots
/// is explicitly unchecked.
void startChallengeMock() {
  _challengeMockInitialized = true;
  for (final day in challengeMockTaskState) {
    day.fillRange(0, kChallengeTasksPerDay, false);
  }
  _challengeStartDate = _dateOnly(_challengeClock());
}

bool get challengeMockHasStarted => _challengeStartDate != null;

/// Calendar-date difference from the start date, using local date components.
/// This is deliberately not a 24-hour Duration: crossing local midnight starts
/// the next challenge day even if fewer than 24 hours have elapsed.
int get challengeMockElapsedDays {
  final start = _challengeStartDate;
  if (start == null) return -1;
  return _calendarDaysBetween(start, _challengeClock());
}

int get challengeMockCurrentDay {
  if (!challengeMockHasStarted) return 0;
  return (challengeMockElapsedDays + 1).clamp(1, kChallengeDayCount);
}

int get challengeMockCurrentDayIndex => challengeMockCurrentDay - 1;

/// True once Day 31 has arrived.
bool get challengeMockDay31Arrived => challengeMockElapsedDays >= 30;

bool get challengeMockDay30FullyCompleted =>
    challengeMockHasStarted &&
    challengeMockElapsedDays >= kChallengeDayCount - 1 &&
    challengeMockDayCompletedCount(kChallengeDayCount - 1) ==
        kChallengeTasksPerDay;

/// Completion is available when Day 30 is fully completed OR Day 31 arrived.
bool get challengeMockIsComplete =>
    challengeMockDay31Arrived || challengeMockDay30FullyCompleted;

/// The current day is editable only while it is still Day 1–30.
bool get challengeMockCanEditToday =>
    challengeMockHasStarted && challengeMockElapsedDays <= 29;

int challengeMockDayCompletedCount(int dayIndex) {
  if (dayIndex < 0 || dayIndex >= kChallengeDayCount) return 0;
  return challengeMockTaskState[dayIndex].where((done) => done).length;
}

bool challengeMockIsDayFullyCompleted(int dayIndex) =>
    challengeMockDayCompletedCount(dayIndex) == kChallengeTasksPerDay;

int get challengeMockTodayCompletedCount {
  if (!challengeMockHasStarted) return 0;
  return challengeMockDayCompletedCount(challengeMockCurrentDayIndex);
}

int get challengeMockTodayPercent =>
    (challengeMockTodayCompletedCount / kChallengeTasksPerDay * 100).round();

double get challengeMockOverallProgress =>
    (challengeMockTotalTasksDone / kChallengeTotalTaskSlots).clamp(0.0, 1.0);

int get challengeMockOverallPercent =>
    (challengeMockOverallProgress * 100).round();

int get challengeMockFullyCompletedDays => List.generate(
  kChallengeDayCount,
  challengeMockIsDayFullyCompleted,
).where((done) => done).length;

int get challengeMockTotalTasksDone => challengeMockTaskState.fold(
  0,
  (total, day) => total + day.where((done) => done).length,
);

/// Longest run of consecutive fully completed days.
int get challengeMockLongestFullStreak {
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
  return longest;
}

/// Updates today's task only. Past days and future days are read-only.
/// Returns whether the update was accepted.
bool setChallengeMockTask(int dayIndex, int taskIndex, bool value) {
  if (!challengeMockCanEditToday) return false;
  if (dayIndex < 0 || dayIndex >= kChallengeDayCount) return false;
  if (taskIndex < 0 || taskIndex >= kChallengeTasksPerDay) return false;
  if (dayIndex != challengeMockCurrentDayIndex) return false;

  challengeMockTaskState[dayIndex][taskIndex] = value;
  return true;
}

/// Arabic-Indic digits used consistently across Challenge UI.
String toArabicDigits(Object value) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final buffer = StringBuffer();
  for (final rune in value.toString().runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(digits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int _calendarDaysBetween(DateTime start, DateTime end) {
  final from = DateTime.utc(start.year, start.month, start.day);
  final to = DateTime.utc(end.year, end.month, end.day);
  return to.difference(from).inDays;
}

void _seedPreviewPastDays(int startOffsetDays) {
  final daysToSeed = math.min(startOffsetDays, kChallengeDayCount);
  for (var day = 0; day < daysToSeed; day++) {
    final completed = switch (day % 7) {
      0 || 1 || 2 => 5,
      3 => 3,
      4 => 0,
      5 => 4,
      _ => 2,
    };
    for (var task = 0; task < completed; task++) {
      challengeMockTaskState[day][task] = true;
    }
  }
}
