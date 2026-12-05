import '../domain/entities/battle_type.dart';

/// Static, in-memory mock data shared by Journey screens.
///
/// Journey models ONE personal commitment. Each day is therefore binary:
/// completed or not. `pending` is only used for today before the user answers,
/// and `future` marks days that have not happened yet.
enum JourneyDayStatus { completed, missed, pending, future }

class JourneyMockDay {
  const JourneyMockDay({
    required this.day,
    required this.date,
    required this.status,
  });

  final int day;
  final String date;
  final JourneyDayStatus status;

  JourneyMockDay copyWith({JourneyDayStatus? status}) =>
      JourneyMockDay(day: day, date: date, status: status ?? this.status);
}

/// Initial mock history, newest first. Day 15 (5 December 2026) is "today".
///
/// TEMPORARY: this static snapshot seeds the mock history below. Replace with
/// repository/controller state when Journey is wired to the domain layer.
const List<JourneyMockDay> _initialJourneyMockHistory = [
  JourneyMockDay(
    day: 15,
    date: '5 ديسمبر 2026',
    status: JourneyDayStatus.pending,
  ),
  JourneyMockDay(
    day: 14,
    date: '4 ديسمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 13,
    date: '3 ديسمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 12,
    date: '2 ديسمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 11,
    date: '1 ديسمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 10,
    date: '30 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 9,
    date: '29 نوفمبر 2026',
    status: JourneyDayStatus.missed,
  ),
  JourneyMockDay(
    day: 8,
    date: '28 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 7,
    date: '27 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 6,
    date: '26 نوفمبر 2026',
    status: JourneyDayStatus.missed,
  ),
  JourneyMockDay(
    day: 5,
    date: '25 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 4,
    date: '24 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 3,
    date: '23 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
  JourneyMockDay(
    day: 2,
    date: '22 نوفمبر 2026',
    status: JourneyDayStatus.missed,
  ),
  JourneyMockDay(
    day: 1,
    date: '21 نوفمبر 2026',
    status: JourneyDayStatus.completed,
  ),
];

/// TEMPORARY: mutable in-memory history for the UI/static phase.
///
/// Nothing is persisted. This whole block is a placeholder and will be
/// replaced when Journey is wired to the repository/controller. Do not treat
/// it as a source of truth for real user data.
final List<JourneyMockDay> journeyMockHistory = List.of(
  _initialJourneyMockHistory,
);

/// TEMPORARY: remembers that the user acknowledged today's compassionate
/// relapse message during this app session. Presentation-only placeholder;
/// replaced when Journey is wired to the repository/controller.
bool _journeyMockRelapseAcknowledged = false;

bool get journeyMockRelapseAcknowledged => _journeyMockRelapseAcknowledged;

void acknowledgeJourneyMockRelapse() {
  _journeyMockRelapseAcknowledged = true;
}

/// TEMPORARY: remembers the battle the user started during this app session.
///
/// This is a presentation-only placeholder so that re-entering Journey from
/// Home opens Journey Home instead of the "لم تبدأ رحلتك بعد" empty state.
/// Nothing is persisted; a real app restart starts from the empty state again.
/// Replaced when Journey is wired to the repository/controller.
BattleType? _journeyMockStartedBattle;

BattleType? get journeyMockStartedBattle => _journeyMockStartedBattle;

bool get journeyMockHasStarted => _journeyMockStartedBattle != null;

void markJourneyMockStarted(BattleType battle) {
  _journeyMockStartedBattle = battle;
}

/// TEMPORARY: restores the initial mock history. Used by tests and preview
/// resets while the feature is static. Also clears the session-only start flag.
void resetJourneyMockHistory() {
  journeyMockHistory
    ..clear()
    ..addAll(_initialJourneyMockHistory);
  _journeyMockRelapseAcknowledged = false;
  _journeyMockStartedBattle = null;
}

/// TEMPORARY: records today's answer in memory. Only today is editable in
/// this phase; past days stay read-only.
void setJourneyTodayStatus(JourneyDayStatus status) {
  if (journeyMockHistory.isEmpty) return;
  journeyMockHistory[0] = journeyMockHistory.first.copyWith(status: status);
  // A new answer re-opens the compassionate message for that answer.
  _journeyMockRelapseAcknowledged = false;
}

/// Today's entry (newest day), or null when there is no history yet.
JourneyMockDay? get journeyMockToday =>
    journeyMockHistory.isEmpty ? null : journeyMockHistory.first;

/// Days that have already been answered, plus today when it is not pending.
///
/// Future days are never part of the elapsed count.
int get journeyMockElapsedDays {
  if (journeyMockHistory.isEmpty) return 0;
  final today = journeyMockHistory.first;
  final pastDays = journeyMockHistory
      .skip(1)
      .where((day) => day.status != JourneyDayStatus.future)
      .length;
  final todayCounts = today.status != JourneyDayStatus.pending;
  return pastDays + (todayCounts ? 1 : 0);
}

/// Number of days marked as completed.
int get journeyMockCompletedDays => journeyMockHistory
    .where((day) => day.status == JourneyDayStatus.completed)
    .length;

/// Overall consistency: completed days over elapsed days.
double get journeyMockConsistency {
  final elapsed = journeyMockElapsedDays;
  if (elapsed == 0) return 0;
  return (journeyMockCompletedDays / elapsed).clamp(0.0, 1.0);
}

/// TEMPORARY: consecutive completed days ending today when today is completed,
/// otherwise ending yesterday. A pending (unanswered) today never breaks the
/// streak. Replaced when Journey is wired to the controller/repository.
int journeyStreakFor(List<JourneyMockDay> history) {
  if (history.isEmpty) return 0;
  final today = history.first;
  final startIndex = today.status == JourneyDayStatus.completed ? 0 : 1;
  var streak = 0;
  for (var i = startIndex; i < history.length; i++) {
    if (history[i].status != JourneyDayStatus.completed) break;
    streak++;
  }
  return streak;
}

/// TEMPORARY: current streak derived from the shared mock history.
int get journeyMockCurrentStreak => journeyStreakFor(journeyMockHistory);

/// Arabic weekday abbreviations for the seven newest mock days, oldest first.
/// 5 December 2026 is a Saturday, so the window ends with "س" (Saturday).
const List<String> journeyMockWeekdayLabels = [
  'ح',
  'ن',
  'ث',
  'ر',
  'خ',
  'ج',
  'س',
];
