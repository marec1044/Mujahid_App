import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';

/// A fixed Saturday so day 15 lines up with the old visual fixtures.
final DateTime testToday = DateTime(2026, 12, 5, 12);

JourneyClock testClock() =>
    () => testToday;

DateTime _dateFrom(DateTime start, int offset) =>
    DateTime(start.year, start.month, start.day + offset);

List<DayAnswer> answersFrom(DateTime start, List<DayAnswerValue?> values) {
  final answers = <DayAnswer>[];
  for (var index = 0; index < values.length; index++) {
    final value = values[index];
    if (value == null) continue;
    answers.add(DayAnswer(date: _dateFrom(start, index), answer: value));
  }
  return answers;
}

/// Day 15: 11 completed, 3 missed, today pending.
FakeJourneyRepository day15Repository({
  BattleType battleType = BattleType.maintainPrayer,
  DayAnswerValue? todayAnswer,
}) {
  final start = DateTime(2026, 11, 21);
  final values = <DayAnswerValue?>[
    DayAnswerValue.completed,
    DayAnswerValue.missed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.missed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.missed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    DayAnswerValue.completed,
    todayAnswer,
  ];
  final repository = FakeJourneyRepository(clock: testClock());
  repository.seedActiveJourney(
    battleType: battleType,
    startDate: start,
    answers: answersFrom(start, values),
  );
  return repository;
}

FakeJourneyRepository firstDayRepository({
  BattleType battleType = BattleType.maintainPrayer,
}) {
  final repository = FakeJourneyRepository(clock: testClock());
  repository.seedActiveJourney(battleType: battleType, startDate: testToday);
  return repository;
}

FakeJourneyRepository allPastMissedRepository() {
  final start = DateTime(2026, 12, 2);
  final repository = FakeJourneyRepository(clock: testClock());
  repository.seedActiveJourney(
    battleType: BattleType.maintainPrayer,
    startDate: start,
    answers: answersFrom(start, [
      DayAnswerValue.missed,
      DayAnswerValue.missed,
      DayAnswerValue.missed,
    ]),
  );
  return repository;
}

FakeJourneyRepository allCompletedRepository() {
  final start = DateTime(2026, 12, 1);
  final repository = FakeJourneyRepository(clock: testClock());
  repository.seedActiveJourney(
    battleType: BattleType.maintainPrayer,
    startDate: start,
    answers: answersFrom(start, [
      DayAnswerValue.completed,
      DayAnswerValue.completed,
      DayAnswerValue.completed,
      DayAnswerValue.completed,
      DayAnswerValue.completed,
    ]),
  );
  return repository;
}

FakeJourneyRepository freshRepository() =>
    FakeJourneyRepository(clock: testClock());
