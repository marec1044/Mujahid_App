/// Static, in-memory mock data shared by Journey screens.
///
/// This is deliberate placeholder data for the UI/static phase: nothing is
/// persisted and nothing is fetched. All Journey screens read from this single
/// source so streak and history views cannot disagree with each other.
enum JourneyDayStatus { completed, partial, missed, future }

class JourneyMockDay {
  const JourneyMockDay({
    required this.day,
    required this.date,
    required this.status,
    required this.completed,
    required this.total,
  });

  final int day;
  final String date;
  final JourneyDayStatus status;
  final int completed;
  final int total;
}

/// Mock history, newest first. The 29 November entry is "today".
const List<JourneyMockDay> journeyMockHistory = [
  JourneyMockDay(
    day: 15,
    date: '29 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 14,
    date: '28 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 13,
    date: '27 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 12,
    date: '26 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 11,
    date: '25 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 10,
    date: '24 نوفمبر 2026',
    status: JourneyDayStatus.partial,
    completed: 4,
    total: 5,
  ),
  JourneyMockDay(
    day: 9,
    date: '23 نوفمبر 2026',
    status: JourneyDayStatus.missed,
    completed: 1,
    total: 5,
  ),
  JourneyMockDay(
    day: 8,
    date: '22 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 7,
    date: '21 نوفمبر 2026',
    status: JourneyDayStatus.partial,
    completed: 3,
    total: 5,
  ),
  JourneyMockDay(
    day: 6,
    date: '20 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 5,
    date: '19 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 4,
    date: '18 نوفمبر 2026',
    status: JourneyDayStatus.partial,
    completed: 3,
    total: 5,
  ),
  JourneyMockDay(
    day: 3,
    date: '17 نوفمبر 2026',
    status: JourneyDayStatus.completed,
    completed: 5,
    total: 5,
  ),
  JourneyMockDay(
    day: 2,
    date: '16 نوفمبر 2026',
    status: JourneyDayStatus.missed,
    completed: 0,
    total: 5,
  ),
  JourneyMockDay(
    day: 1,
    date: '15 نوفمبر 2026',
    status: JourneyDayStatus.partial,
    completed: 2,
    total: 5,
  ),
];

/// Consecutive completed days counted back from the newest mock day.
int get journeyMockCurrentStreak {
  var streak = 0;
  for (final day in journeyMockHistory) {
    if (day.status != JourneyDayStatus.completed) break;
    streak++;
  }
  return streak;
}

/// Arabic weekday abbreviations for the seven newest mock days, oldest first.
/// 29 November 2026 is a Sunday, so the window ends with "ح" (Sunday).
const List<String> journeyMockWeekdayLabels = [
  'ن',
  'ث',
  'ر',
  'خ',
  'ج',
  'س',
  'ح',
];
