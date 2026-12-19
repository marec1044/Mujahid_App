import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/di/journey_cubit_factory.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/entities/journey.dart';
import 'package:mujahid/features/journey/domain/repositories/journey_repository.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';
import 'package:mujahid/features/journey/presentation/state/journey_cubit.dart';
import 'package:mujahid/features/journey/presentation/state/journey_state.dart';

void main() {
  late DateTime now;
  late FakeJourneyRepository repository;
  late JourneyCubit cubit;

  setUp(() {
    now = DateTime(2026, 12, 5, 8, 30);
    repository = FakeJourneyRepository(clock: () => now);
    cubit = JourneyCubit(repository: repository, clock: () => now);
  });

  tearDown(() async {
    await cubit.close();
    repository.dispose();
  });

  JourneyData dataOf(JourneyCubit cubit) {
    final state = cubit.state;
    expect(state, isA<JourneyReady>());
    return (state as JourneyReady).data;
  }

  test('explicitly starts loading while the repository is pending', () async {
    final pending = _PendingJourneyRepository();
    final pendingCubit = JourneyCubit(repository: pending, clock: () => now);
    expect(pendingCubit.state, isA<JourneyLoading>());
    await pendingCubit.close();
    await pending.controller.close();
  });

  test('settles on noActive for an empty journey', () async {
    await pumpEventQueue();
    expect(cubit.state, isA<JourneyNoActive>());
  });

  test('startJourney creates a day-one active journey', () async {
    await pumpEventQueue();
    await cubit.startJourney(BattleType.maintainPrayer);
    await pumpEventQueue();

    final data = dataOf(cubit);
    expect(data.journey.battleType, BattleType.maintainPrayer);
    expect(data.currentDayNumber, 1);
    expect(data.todayState, JourneyDayState.pending);
    expect(data.progressTotalDays, 0);
    expect(data.totalCompletedDays, 0);
  });

  test('answerToday records and switches today\'s answer', () async {
    await pumpEventQueue();
    await cubit.startJourney(BattleType.maintainPrayer);
    await pumpEventQueue();

    await cubit.answerToday(true);
    await pumpEventQueue();
    var data = dataOf(cubit);
    expect(data.todayState, JourneyDayState.completed);
    expect(data.totalCompletedDays, 1);
    expect(data.progressTotalDays, 1);
    expect(data.currentStreak, 1);

    await cubit.answerToday(false);
    await pumpEventQueue();
    data = dataOf(cubit);
    expect(data.todayState, JourneyDayState.missed);
    expect(data.totalCompletedDays, 0);
    expect(data.progressTotalDays, 1);
    expect(data.currentStreak, 0);
  });

  test('change battle ends the old journey and starts a new day one', () async {
    await pumpEventQueue();
    await cubit.startJourney(BattleType.maintainPrayer);
    await pumpEventQueue();
    await cubit.answerToday(true);
    await pumpEventQueue();
    final oldId = dataOf(cubit).journey.id;

    await cubit.endActiveJourney();
    await pumpEventQueue();
    expect(cubit.state, isA<JourneyNoActive>());

    // Ending is not deleting: the old answers are still readable.
    final oldAnswers = await repository.watchDayAnswers(oldId).first;
    expect(oldAnswers, hasLength(1));

    await cubit.startJourney(BattleType.dailyQuran);
    await pumpEventQueue();
    final data = dataOf(cubit);
    expect(data.journey.id, isNot(oldId));
    expect(data.journey.battleType, BattleType.dailyQuran);
    expect(data.currentDayNumber, 1);
    expect(data.todayState, JourneyDayState.pending);
    expect(data.totalCompletedDays, 0);
  });

  test('answering and ending without an active journey is safe', () async {
    await pumpEventQueue();
    await cubit.answerToday(true);
    expect(cubit.state, isA<JourneyNoActive>());

    await cubit.endActiveJourney();
    expect(cubit.state, isA<JourneyNoActive>());
  });

  test(
    'refreshForToday recomputes after midnight without breaking streaks',
    () async {
      await pumpEventQueue();
      await cubit.startJourney(BattleType.maintainPrayer);
      await pumpEventQueue();
      await cubit.answerToday(true);
      await pumpEventQueue();

      now = DateTime(2026, 12, 6, 0, 0, 1);
      cubit.refreshForToday();
      await pumpEventQueue();

      final data = dataOf(cubit);
      expect(data.currentDayNumber, 2);
      expect(data.todayState, JourneyDayState.pending);
      expect(data.progressTotalDays, 1);
      expect(data.totalCompletedDays, 1);
      expect(data.currentStreak, 1);
    },
  );

  test('repositories are isolated per uid and cleared on switch', () async {
    JourneyCubitFactory.reset();
    addTearDown(JourneyCubitFactory.reset);

    final repoA = JourneyCubitFactory.repositoryFor('user-a');
    final cubitA = JourneyCubit(repository: repoA, clock: () => now);
    await pumpEventQueue();
    await cubitA.startJourney(BattleType.maintainPrayer);
    await pumpEventQueue();
    expect(cubitA.state, isA<JourneyReady>());
    await cubitA.close();

    final repoB = JourneyCubitFactory.repositoryFor('user-b');
    expect(identical(repoA, repoB), isFalse);
    final cubitB = JourneyCubit(repository: repoB, clock: () => now);
    await pumpEventQueue();
    expect(cubitB.state, isA<JourneyNoActive>());
    await cubitB.close();

    // Switching back clears the previous fake state, so no user sees another
    // user's journey.
    final repoAAgain = JourneyCubitFactory.repositoryFor('user-a');
    expect(identical(repoA, repoAAgain), isFalse);
    final cubitAAgain = JourneyCubit(repository: repoAAgain, clock: () => now);
    await pumpEventQueue();
    expect(cubitAAgain.state, isA<JourneyNoActive>());
    await cubitAAgain.close();
  });

  test('error state can retry and recover', () async {
    final flaky = _FlakyJourneyRepository();
    final flakyCubit = JourneyCubit(repository: flaky, clock: () => now);
    await pumpEventQueue();
    expect(flakyCubit.state, isA<JourneyError>());

    flaky.fail = false;
    await flakyCubit.retry();
    await pumpEventQueue();
    expect(flakyCubit.state, isA<JourneyNoActive>());
    await flakyCubit.close();
  });

  test(
    'unauthenticated cubit emits a calm error instead of throwing',
    () async {
      final anonymous = JourneyCubit.unauthenticated(clock: () => now);
      expect(anonymous.state, isA<JourneyError>());
      await anonymous.close();
    },
  );
}

class _PendingJourneyRepository implements JourneyRepository {
  final controller = StreamController<Journey?>.broadcast();

  @override
  Stream<List<Journey>> watchJourneys() => const Stream<List<Journey>>.empty();

  @override
  Stream<Journey?> watchActiveJourney() => controller.stream;

  @override
  Future<Journey> startJourney(BattleType battleType) =>
      throw UnimplementedError();

  @override
  Future<void> endActiveJourney() => throw UnimplementedError();

  @override
  Future<void> answerToday(bool completed) => throw UnimplementedError();

  @override
  Stream<List<DayAnswer>> watchDayAnswers(String journeyId) =>
      const Stream<List<DayAnswer>>.empty();
}

class _FlakyJourneyRepository implements JourneyRepository {
  final FakeJourneyRepository _delegate = FakeJourneyRepository();
  bool fail = true;

  @override
  Stream<List<Journey>> watchJourneys() => _delegate.watchJourneys();

  @override
  Stream<Journey?> watchActiveJourney() {
    if (fail) return Stream<Journey?>.error(StateError('offline'));
    return _delegate.watchActiveJourney();
  }

  @override
  Future<Journey> startJourney(BattleType battleType) =>
      _delegate.startJourney(battleType);

  @override
  Future<void> endActiveJourney() => _delegate.endActiveJourney();

  @override
  Future<void> answerToday(bool completed) => _delegate.answerToday(completed);

  @override
  Stream<List<DayAnswer>> watchDayAnswers(String journeyId) =>
      _delegate.watchDayAnswers(journeyId);
}
