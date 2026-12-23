import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/data/repositories/fake_challenge_repository.dart';
import 'package:mujahid/features/challenge/di/challenge_cubit_factory.dart';
import 'package:mujahid/features/challenge/domain/entities/challenge.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';
import 'package:mujahid/features/challenge/domain/repositories/challenge_repository.dart';
import 'package:mujahid/features/challenge/presentation/state/challenge_cubit.dart';
import 'package:mujahid/features/challenge/presentation/state/challenge_state.dart';

void main() {
  late DateTime now;
  late FakeChallengeRepository repository;
  late ChallengeCubit cubit;

  setUp(() async {
    now = DateTime(2026, 12, 5, 8, 30);
    repository = FakeChallengeRepository(clock: () => now);
    cubit = ChallengeCubit(repository: repository, clock: () => now);
    // Let the cubit attach to the repository streams before a test seeds data.
    await pumpEventQueue();
  });

  tearDown(() async {
    await cubit.close();
    repository.dispose();
  });

  ChallengeData dataOf(ChallengeCubit cubit) {
    final state = cubit.state;
    if (state is ChallengeInProgress) return state.data;
    if (state is ChallengeCompleted) return state.data;
    fail('Expected an in-progress or completed state, got $state');
  }

  test('explicitly starts loading while the repository is pending', () async {
    final pending = _PendingChallengeRepository();
    final pendingCubit = ChallengeCubit(repository: pending, clock: () => now);
    expect(pendingCubit.state, isA<ChallengeLoading>());
    await pendingCubit.close();
    await pending.controller.close();
  });

  test('settles on notStarted for an empty repository', () async {
    await pumpEventQueue();
    expect(cubit.state, isA<ChallengeNotStarted>());
  });

  test('startChallenge creates a day-one in-progress challenge', () async {
    await pumpEventQueue();
    await cubit.startChallenge();
    await pumpEventQueue();

    expect(cubit.state, isA<ChallengeInProgress>());
    final data = dataOf(cubit);
    expect(data.challenge.status, ChallengeStatus.active);
    expect(data.currentDay, 1);
    expect(data.elapsedDays, 0);
    expect(data.todayCompletedCount, 0);
    expect(data.totalTasksDone, 0);
    expect(data.todayTaskStates, everyElement(isFalse));
    expect(data.records, isEmpty);
  });

  test('setTask toggles today and updates every derived value', () async {
    await pumpEventQueue();
    await cubit.startChallenge();
    await pumpEventQueue();

    await cubit.setTask(ChallengeTask.prayer, true);
    await pumpEventQueue();

    var data = dataOf(cubit);
    expect(data.todayCompletedCount, 1);
    expect(data.todayPercent, 20);
    expect(data.todayProgress, closeTo(0.2, 0.0001));
    expect(data.todayTaskStates[ChallengeTask.prayer.index], isTrue);
    expect(data.totalTasksDone, 1);
    expect(data.overallPercent, 1);
    expect(data.days.first.completedCount, 1);
    expect(await repository.watchTaskRecords(data.challenge.id).first, [
      TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: true),
    ]);

    await cubit.setTask(ChallengeTask.prayer, false);
    await pumpEventQueue();

    data = dataOf(cubit);
    expect(data.todayCompletedCount, 0);
    expect(data.todayPercent, 0);
    expect(data.todayTaskStates[ChallengeTask.prayer.index], isFalse);
    expect(data.totalTasksDone, 0);
    expect(await repository.watchTaskRecords(data.challenge.id).first, [
      TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: false),
    ]);
  });

  test(
    'midnight moves to the next day and keeps yesterday read-only',
    () async {
      await pumpEventQueue();
      await cubit.startChallenge();
      await pumpEventQueue();
      await cubit.setTask(ChallengeTask.prayer, true);
      await pumpEventQueue();

      now = DateTime(2026, 12, 6, 0, 0, 1);
      cubit.refreshForToday();
      await pumpEventQueue();

      var data = dataOf(cubit);
      expect(data.currentDay, 2);
      expect(data.todayCompletedCount, 0);
      expect(data.todayTaskStates, everyElement(isFalse));
      expect(data.totalTasksDone, 1);
      expect(data.days[0].completedCount, 1);
      expect(data.days[1].isToday, isTrue);

      await cubit.setTask(ChallengeTask.quran, true);
      await pumpEventQueue();

      data = dataOf(cubit);
      expect(data.currentDay, 2);
      expect(data.todayCompletedCount, 1);
      expect(data.totalTasksDone, 2);
      expect(
        (await repository.watchTaskRecords(data.challenge.id).first).map(
          (record) => (record.dayIndex, record.task),
        ),
        [(1, ChallengeTask.prayer), (2, ChallengeTask.quran)],
      );
    },
  );

  test('day 30 at 5/5 completes, and day 31 keeps completion', () async {
    repository.seedActiveChallenge(startDate: DateTime(2026, 11, 6));
    await pumpEventQueue();

    var data = dataOf(cubit);
    expect(data.currentDay, 30);
    expect(data.day30FullyCompleted, isFalse);
    expect(cubit.state, isA<ChallengeInProgress>());

    for (final task in ChallengeTask.values) {
      await cubit.setTask(task, true);
    }
    await pumpEventQueue();

    expect(cubit.state, isA<ChallengeCompleted>());
    data = dataOf(cubit);
    expect(data.day30FullyCompleted, isTrue);
    expect(data.isComplete, isTrue);
    expect(data.todayCompletedCount, 5);
    expect(data.fullyCompletedDays, 1);
    expect(data.totalTasksDone, 5);

    now = DateTime(2026, 12, 6, 0, 0, 1);
    cubit.refreshForToday();
    await pumpEventQueue();

    expect(cubit.state, isA<ChallengeCompleted>());
    data = dataOf(cubit);
    expect(data.day31Arrived, isTrue);
    expect(data.isComplete, isTrue);
    expect(data.canEditToday, isFalse);
  });

  test('day 31 arrival alone completes an empty run', () async {
    repository.seedActiveChallenge(startDate: DateTime(2026, 11, 5));
    await pumpEventQueue();

    expect(cubit.state, isA<ChallengeCompleted>());
    final data = dataOf(cubit);
    expect(data.day31Arrived, isTrue);
    expect(data.isComplete, isTrue);
    expect(data.todayCompletedCount, 0);
  });

  test(
    'ending abandons without deleting, and a new start is day one',
    () async {
      await pumpEventQueue();
      await cubit.startChallenge();
      await pumpEventQueue();
      await cubit.setTask(ChallengeTask.prayer, true);
      await pumpEventQueue();

      final oldId = dataOf(cubit).challenge.id;
      final oldRecords = await repository.watchTaskRecords(oldId).first;

      await cubit.endActiveChallenge();
      await pumpEventQueue();

      expect(cubit.state, isA<ChallengeNotStarted>());
      expect(await repository.watchActiveChallenge().first, isNull);
      expect(await repository.watchTaskRecords(oldId).first, oldRecords);

      await cubit.startChallenge();
      await pumpEventQueue();

      final data = dataOf(cubit);
      expect(data.challenge.id, isNot(oldId));
      expect(data.currentDay, 1);
      expect(data.todayCompletedCount, 0);
      expect(data.records, isEmpty);
    },
  );

  test('toggling without an active challenge is calm and safe', () async {
    await pumpEventQueue();
    await cubit.setTask(ChallengeTask.prayer, true);
    expect(cubit.state, isA<ChallengeNotStarted>());

    await cubit.endActiveChallenge();
    expect(cubit.state, isA<ChallengeNotStarted>());
  });

  test('repositories are isolated per uid and cleared on switch', () async {
    ChallengeCubitFactory.reset();
    addTearDown(ChallengeCubitFactory.reset);

    final repoA = ChallengeCubitFactory.repositoryFor(
      'user-a',
      clock: () => now,
    );
    final cubitA = ChallengeCubit(repository: repoA, clock: () => now);
    await pumpEventQueue();
    await cubitA.startChallenge();
    await pumpEventQueue();
    expect(cubitA.state, isA<ChallengeInProgress>());
    await cubitA.close();

    final repoB = ChallengeCubitFactory.repositoryFor(
      'user-b',
      clock: () => now,
    );
    expect(identical(repoA, repoB), isFalse);
    final cubitB = ChallengeCubit(repository: repoB, clock: () => now);
    await pumpEventQueue();
    expect(cubitB.state, isA<ChallengeNotStarted>());
    await cubitB.close();

    // Switching back clears the previous fake state, so no user sees another
    // user's challenge.
    final repoAAgain = ChallengeCubitFactory.repositoryFor(
      'user-a',
      clock: () => now,
    );
    expect(identical(repoA, repoAAgain), isFalse);
    final cubitAAgain = ChallengeCubit(
      repository: repoAAgain,
      clock: () => now,
    );
    await pumpEventQueue();
    expect(cubitAAgain.state, isA<ChallengeNotStarted>());
    await cubitAAgain.close();
  });

  test('error state can retry and recover', () async {
    final flaky = _FlakyChallengeRepository();
    final flakyCubit = ChallengeCubit(repository: flaky, clock: () => now);
    await pumpEventQueue();
    expect(flakyCubit.state, isA<ChallengeError>());

    flaky.fail = false;
    await flakyCubit.retry();
    await pumpEventQueue();
    expect(flakyCubit.state, isA<ChallengeNotStarted>());
    await flakyCubit.close();
  });

  test(
    'failed end does not flash success or hide a Firestore rejection',
    () async {
      final flaky = _RollbackChallengeRepository(now);
      final tested = ChallengeCubit(repository: flaky, clock: () => now);
      await pumpEventQueue();
      final states = <ChallengeState>[];
      final subscription = tested.stream.listen(states.add);

      final ending = tested.endActiveChallenge();
      await pumpEventQueue();
      expect(tested.state, isA<ChallengeInProgress>());
      expect(states.whereType<ChallengeNotStarted>(), isEmpty);

      flaky.reject.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await ending;
      await pumpEventQueue();
      expect(
        (tested.state as ChallengeError).message,
        contains('صلاحية الحفظ'),
      );

      flaky.controller.add(flaky.challenge);
      await pumpEventQueue();
      expect(tested.state, isA<ChallengeError>());
      await tested.retry();
      await pumpEventQueue();
      expect(tested.state, isA<ChallengeInProgress>());
      await subscription.cancel();
      await tested.close();
      await flaky.controller.close();
    },
  );

  test(
    'unauthenticated cubit emits a calm error instead of throwing',
    () async {
      final anonymous = ChallengeCubit.unauthenticated(clock: () => now);
      expect(anonymous.state, isA<ChallengeError>());
      await anonymous.close();
    },
  );
}

class _RollbackChallengeRepository implements ChallengeRepository {
  _RollbackChallengeRepository(DateTime now)
    : challenge = Challenge(
        id: 'test',
        status: ChallengeStatus.active,
        startedAt: now,
        startDate: DateTime(now.year, now.month, now.day),
      );
  final Challenge challenge;
  final controller = StreamController<Challenge?>.broadcast();
  final reject = Completer<void>();

  @override
  Stream<Challenge?> watchActiveChallenge() async* {
    yield challenge;
    yield* controller.stream;
  }

  @override
  Future<void> endActiveChallenge() async {
    controller.add(null);
    await reject.future;
  }

  @override
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId) =>
      Stream.value(const []);
  @override
  Future<Challenge> startChallenge() => throw UnimplementedError();
  @override
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done) =>
      throw UnimplementedError();
}

class _PendingChallengeRepository implements ChallengeRepository {
  final controller = StreamController<Challenge?>.broadcast();

  @override
  Stream<Challenge?> watchActiveChallenge() => controller.stream;

  @override
  Future<Challenge> startChallenge() => throw UnimplementedError();

  @override
  Future<void> endActiveChallenge() => throw UnimplementedError();

  @override
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done) =>
      throw UnimplementedError();

  @override
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId) =>
      const Stream<List<TaskRecord>>.empty();
}

class _FlakyChallengeRepository implements ChallengeRepository {
  final FakeChallengeRepository _delegate = FakeChallengeRepository();
  bool fail = true;

  @override
  Stream<Challenge?> watchActiveChallenge() {
    if (fail) return Stream<Challenge?>.error(StateError('offline'));
    return _delegate.watchActiveChallenge();
  }

  @override
  Future<Challenge> startChallenge() => _delegate.startChallenge();

  @override
  Future<void> endActiveChallenge() => _delegate.endActiveChallenge();

  @override
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done) =>
      _delegate.setTask(dayIndex, task, done);

  @override
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId) =>
      _delegate.watchTaskRecords(challengeId);
}
