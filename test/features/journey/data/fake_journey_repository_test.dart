import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/entities/journey_status.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';

void main() {
  late DateTime now;
  late FakeJourneyRepository repository;

  setUp(() {
    now = DateTime(2026, 12, 5, 8, 30);
    repository = FakeJourneyRepository(clock: () => now);
  });

  tearDown(() => repository.dispose());

  test(
    'startJourney creates one active journey with a local start date',
    () async {
      final journey = await repository.startJourney(BattleType.maintainPrayer);

      expect(journey.status, JourneyStatus.active);
      expect(journey.battleType, BattleType.maintainPrayer);
      expect(journey.startedAt, now);
      expect(journey.startDate, DateTime(2026, 12, 5));
      expect(journey.endedAt, isNull);
      expect((await repository.watchActiveJourney().first)?.id, journey.id);
    },
  );

  test('starting another journey ends the previous active one', () async {
    await repository.startJourney(BattleType.maintainPrayer);
    now = now.add(const Duration(minutes: 1));
    final second = await repository.startJourney(BattleType.dailyQuran);

    expect((await repository.watchActiveJourney().first)?.id, second.id);

    // If the first journey were still active it would become current here.
    await repository.endActiveJourney();
    expect(await repository.watchActiveJourney().first, isNull);
  });

  test('watchJourneys includes ended journeys newest first', () async {
    final first = await repository.startJourney(BattleType.maintainPrayer);
    now = now.add(const Duration(minutes: 1));
    final second = await repository.startJourney(BattleType.dailyQuran);

    final journeys = await repository.watchJourneys().first;
    expect(journeys.map((journey) => journey.id), [second.id, first.id]);
    expect(journeys.last.status, JourneyStatus.ended);
  });

  test('endActiveJourney clears the active journey', () async {
    await repository.startJourney(BattleType.wakeForFajr);
    await repository.endActiveJourney();

    expect(await repository.watchActiveJourney().first, isNull);
  });

  test('answerToday stores one explicit answer', () async {
    final journey = await repository.startJourney(BattleType.maintainPrayer);
    await repository.answerToday(true);

    final answers = await repository.watchDayAnswers(journey.id).first;
    expect(answers, [
      DayAnswer(date: DateTime(2026, 12, 5), answer: DayAnswerValue.completed),
    ]);
  });

  test('switching today\'s answer replaces the stored answer', () async {
    final journey = await repository.startJourney(BattleType.maintainPrayer);

    await repository.answerToday(true);
    await repository.answerToday(false);

    final answers = await repository.watchDayAnswers(journey.id).first;
    expect(answers.length, 1);
    expect(answers.single.date, DateTime(2026, 12, 5));
    expect(answers.single.answer, DayAnswerValue.missed);
    expect(journeyCurrentStreak(answers, () => now), 0);
  });

  test('answering without an active journey throws', () async {
    await expectLater(repository.answerToday(true), throwsStateError);
  });

  test('ending without an active journey throws', () async {
    await expectLater(repository.endActiveJourney(), throwsStateError);
  });

  test('midnight boundary stores a new day answer', () async {
    final journey = await repository.startJourney(BattleType.maintainPrayer);
    now = DateTime(2026, 12, 5, 23, 59, 59);
    await repository.answerToday(true);

    now = DateTime(2026, 12, 6, 0, 0, 0);
    await repository.answerToday(false);

    final answers = await repository.watchDayAnswers(journey.id).first;
    expect(answers.map((answer) => answer.date), [
      DateTime(2026, 12, 5),
      DateTime(2026, 12, 6),
    ]);
    expect(answers.first.answer, DayAnswerValue.completed);
    expect(answers.last.answer, DayAnswerValue.missed);
    expect(journeyCurrentStreak(answers, () => now), 1);
  });

  test('day answers are scoped to their journey', () async {
    final first = await repository.startJourney(BattleType.maintainPrayer);
    await repository.answerToday(true);

    now = now.add(const Duration(minutes: 1));
    final second = await repository.startJourney(BattleType.dailyQuran);

    expect(await repository.watchDayAnswers(first.id).first, hasLength(1));
    expect(await repository.watchDayAnswers(second.id).first, isEmpty);
  });
}
