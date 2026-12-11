import '../entities/day_answer.dart';

/// Injectable time source for Journey derivations and the fake repository.
typedef JourneyClock = DateTime Function();

/// All day-level states the UI can render.
///
/// [completed] and [missed] come from stored [DayAnswer]s. [pending] and
/// [future] are always derived from dates.
enum JourneyDayState { completed, missed, pending, future }

/// Strips time and timezone noise, keeping the local calendar date.
DateTime journeyDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Full calendar days between [startDate] and the clock's date.
///
/// Day 1 (the start date) has elapsed 0 days.
int journeyElapsedDays(DateTime startDate, JourneyClock clock) {
  final start = journeyDateOnly(startDate);
  final today = journeyDateOnly(clock());
  // Compare UTC dates so DST transitions cannot add or remove a day.
  final startUtc = DateTime.utc(start.year, start.month, start.day);
  final todayUtc = DateTime.utc(today.year, today.month, today.day);
  return todayUtc.difference(startUtc).inDays;
}

/// 1-based day number: the start date is day 1.
int journeyCurrentDayNumber(DateTime startDate, JourneyClock clock) =>
    journeyElapsedDays(startDate, clock) + 1;

/// Number of days explicitly marked completed.
int journeyTotalCompletedDays(Iterable<DayAnswer> answers) =>
    answers.where((answer) => answer.answer == DayAnswerValue.completed).length;

/// The denominator used by «N من M يومًا».
///
/// It counts every past day of the journey plus today only when today has an
/// explicit answer. A pending first day therefore has a total of zero rather
/// than one, so the UI never reports progress for an unanswered day.
int journeyProgressTotalDays({
  required DateTime startDate,
  required Iterable<DayAnswer> answers,
  required JourneyClock clock,
}) {
  final elapsed = journeyElapsedDays(startDate, clock);
  final pastDays = elapsed < 0 ? 0 : elapsed;
  final today = journeyDateOnly(clock());
  final answeredToday = _answersByDate(answers).containsKey(today);
  return pastDays + (answeredToday ? 1 : 0);
}

/// Derived state for a single calendar date.
///
/// Stored answers win. Otherwise:
/// - dates after the clock's date are [JourneyDayState.future];
/// - today without an answer is [JourneyDayState.pending];
/// - any earlier unanswered day is treated as [JourneyDayState.missed].
JourneyDayState journeyDayStateForDate({
  required DateTime date,
  required JourneyClock clock,
  required Iterable<DayAnswer> answers,
}) {
  final target = journeyDateOnly(date);
  final today = journeyDateOnly(clock());

  if (target.isAfter(today)) return JourneyDayState.future;

  final stored = _answersByDate(answers)[target];
  if (stored != null) {
    return stored.answer == DayAnswerValue.completed
        ? JourneyDayState.completed
        : JourneyDayState.missed;
  }

  if (target == today) return JourneyDayState.pending;
  return JourneyDayState.missed;
}

/// Consecutive completed days used for the current streak.
///
/// - Completed today: the run ends today.
/// - Pending today: the run ends yesterday, so an unanswered today does not
///   break it.
/// - Missed today: the run also ends yesterday; today itself is not counted.
/// - Any unrecorded past day or missed day ends the run.
int journeyCurrentStreak(Iterable<DayAnswer> answers, JourneyClock clock) {
  final byDate = _answersByDate(answers);
  final today = journeyDateOnly(clock());
  final todayAnswer = byDate[today];
  var cursor = todayAnswer?.answer == DayAnswerValue.completed
      ? today
      : _previousDate(today);

  var streak = 0;
  while (true) {
    final answer = byDate[cursor];
    if (answer == null || answer.answer != DayAnswerValue.completed) {
      break;
    }
    streak++;
    cursor = _previousDate(cursor);
  }
  return streak;
}

Map<DateTime, DayAnswer> _answersByDate(Iterable<DayAnswer> answers) {
  return {for (final answer in answers) journeyDateOnly(answer.date): answer};
}

DateTime _previousDate(DateTime date) =>
    DateTime(date.year, date.month, date.day - 1);
