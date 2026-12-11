import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/services/journey_derived.dart';

/// One derived day in the journey history / streak strip.
class JourneyDayEntry {
  const JourneyDayEntry({
    required this.dayNumber,
    required this.date,
    required this.state,
  });

  final int dayNumber;
  final DateTime date;
  final JourneyDayState state;
}

/// Everything the Journey screens need for one active journey.
///
/// Only [journey] and [answers] come from storage. Every count, state and
/// streak below is derived with the injected clock.
class JourneyData {
  const JourneyData({
    required this.journey,
    required this.answers,
    required this.currentDayNumber,
    required this.elapsedDays,
    required this.totalCompletedDays,
    required this.currentStreak,
    required this.progressTotalDays,
    required this.todayState,
    required this.days,
  });

  factory JourneyData.from({
    required Journey journey,
    required Iterable<DayAnswer> answers,
    required JourneyClock clock,
  }) {
    final answerList = answers.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final elapsed = journeyElapsedDays(journey.startDate, clock);
    final start = journeyDateOnly(journey.startDate);
    final today = journeyDateOnly(clock());
    final todayState = journeyDayStateForDate(
      date: today,
      clock: clock,
      answers: answerList,
    );

    final days = <JourneyDayEntry>[];
    if (elapsed >= 0) {
      for (var index = 0; index <= elapsed; index++) {
        final date = DateTime(start.year, start.month, start.day + index);
        days.add(
          JourneyDayEntry(
            dayNumber: index + 1,
            date: date,
            state: journeyDayStateForDate(
              date: date,
              clock: clock,
              answers: answerList,
            ),
          ),
        );
      }
    }

    return JourneyData(
      journey: journey,
      answers: List<DayAnswer>.unmodifiable(answerList),
      currentDayNumber: elapsed < 0 ? 1 : elapsed + 1,
      elapsedDays: elapsed < 0 ? 0 : elapsed,
      totalCompletedDays: journeyTotalCompletedDays(answerList),
      currentStreak: journeyCurrentStreak(answerList, clock),
      progressTotalDays: journeyProgressTotalDays(
        startDate: journey.startDate,
        answers: answerList,
        clock: clock,
      ),
      todayState: todayState,
      days: List<JourneyDayEntry>.unmodifiable(days),
    );
  }

  final Journey journey;
  final List<DayAnswer> answers;
  final int currentDayNumber;
  final int elapsedDays;
  final int totalCompletedDays;
  final int currentStreak;
  final int progressTotalDays;
  final JourneyDayState todayState;
  final List<JourneyDayEntry> days;

  BattleType get battleType => journey.battleType;

  bool get todayAnswered =>
      todayState == JourneyDayState.completed ||
      todayState == JourneyDayState.missed;

  double get consistency => progressTotalDays == 0
      ? 0
      : (totalCompletedDays / progressTotalDays).clamp(0.0, 1.0);
}

/// Explicit states for the Journey cubit.
sealed class JourneyState {
  const JourneyState();
}

final class JourneyLoading extends JourneyState {
  const JourneyLoading();
}

final class JourneyNoActive extends JourneyState {
  const JourneyNoActive();
}

final class JourneyError extends JourneyState {
  const JourneyError(this.message);

  final String message;
}

final class JourneyReady extends JourneyState {
  const JourneyReady(this.data);

  final JourneyData data;
}
