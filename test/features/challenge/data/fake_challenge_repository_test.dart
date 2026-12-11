import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/data/repositories/fake_challenge_repository.dart';
import 'package:mujahid/features/challenge/domain/entities/challenge.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';
import 'package:mujahid/features/challenge/domain/services/challenge_derived.dart';

void main() {
  late DateTime now;
  late FakeChallengeRepository repository;

  setUp(() {
    now = DateTime(2026, 12, 5, 12);
    repository = FakeChallengeRepository(clock: () => now);
  });

  tearDown(() => repository.dispose());

  test('starts with no active challenge', () async {
    expect(await repository.watchActiveChallenge().first, isNull);
  });

  test('startChallenge creates one active challenge for today', () async {
    final challenge = await repository.startChallenge();

    expect(challenge.status, ChallengeStatus.active);
    expect(challenge.startedAt, now);
    expect(challenge.startDate, DateTime(2026, 12, 5));
    expect(await repository.watchActiveChallenge().first, challenge);
    expect(await repository.watchTaskRecords(challenge.id).first, isEmpty);
  });

  test('starting another challenge abandons the previous one', () async {
    final first = await repository.startChallenge();
    await repository.setTask(1, ChallengeTask.prayer, true);

    final second = await repository.startChallenge();

    expect(second.id, isNot(first.id));
    expect(await repository.watchActiveChallenge().first, second);
    // Ending the new one leaves no active challenge, proving the first is gone.
    await repository.endActiveChallenge();
    expect(await repository.watchActiveChallenge().first, isNull);
    // The abandoned run still owns its explicit records.
    expect(await repository.watchTaskRecords(first.id).first, [
      TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: true),
    ]);
    expect(await repository.watchTaskRecords(second.id).first, isEmpty);
  });

  test(
    'endActiveChallenge abandons and requires an active challenge',
    () async {
      await repository.startChallenge();
      await repository.endActiveChallenge();
      expect(await repository.watchActiveChallenge().first, isNull);
      await expectLater(repository.endActiveChallenge(), throwsStateError);
    },
  );

  test('setTask stores one explicit manual record', () async {
    final challenge = await repository.startChallenge();
    await repository.setTask(1, ChallengeTask.quran, true);

    expect(await repository.watchTaskRecords(challenge.id).first, [
      TaskRecord(
        dayIndex: 1,
        task: ChallengeTask.quran,
        done: true,
        source: ChallengeTaskSource.manual,
      ),
    ]);
  });

  test('setTask records an explicit unchecked change', () async {
    final challenge = await repository.startChallenge();
    await repository.setTask(1, ChallengeTask.prayer, true);
    await repository.setTask(1, ChallengeTask.prayer, false);

    final records = await repository.watchTaskRecords(challenge.id).first;
    expect(records, hasLength(1));
    expect(records.single.done, isFalse);
    expect(challengeTotalTasksDone(records), 0);
  });

  test('records are ordered by day then task order', () async {
    final challenge = await repository.startChallenge();
    await repository.setTask(1, ChallengeTask.personalJihad, true);
    await repository.setTask(1, ChallengeTask.prayer, true);
    await repository.setTask(1, ChallengeTask.quran, true);

    final records = await repository.watchTaskRecords(challenge.id).first;
    expect(records.map((record) => record.task), [
      ChallengeTask.prayer,
      ChallengeTask.quran,
      ChallengeTask.personalJihad,
    ]);
  });

  test('setTask requires an active challenge', () async {
    await expectLater(
      repository.setTask(1, ChallengeTask.prayer, true),
      throwsStateError,
    );
  });

  test('setTask rejects day indexes outside 1..30', () async {
    await repository.startChallenge();
    await expectLater(
      repository.setTask(0, ChallengeTask.prayer, true),
      throwsRangeError,
    );
    await expectLater(
      repository.setTask(31, ChallengeTask.prayer, true),
      throwsRangeError,
    );
  });

  test('past and future days are read-only', () async {
    await repository.startChallenge(); // day 1
    await repository.setTask(1, ChallengeTask.prayer, true);

    await expectLater(
      repository.setTask(2, ChallengeTask.prayer, true),
      throwsStateError,
    );
    await repository.setTask(1, ChallengeTask.quran, true);
  });

  test('midnight advances the day and locks yesterday', () async {
    final challenge = await repository.startChallenge();
    await repository.setTask(1, ChallengeTask.prayer, true);

    now = DateTime(2026, 12, 6, 0);
    await expectLater(
      repository.setTask(1, ChallengeTask.quran, true),
      throwsStateError,
    );
    await repository.setTask(2, ChallengeTask.quran, true);

    final records = await repository.watchTaskRecords(challenge.id).first;
    expect(records.map((record) => (record.dayIndex, record.task)), [
      (1, ChallengeTask.prayer),
      (2, ChallengeTask.quran),
    ]);
  });

  test('day 15 allows only day 15 edits', () async {
    final challenge = repository.seedActiveChallenge(
      startDate: DateTime(2026, 11, 21),
    );
    now = DateTime(2026, 12, 5); // 14 elapsed days → day 15

    await expectLater(
      repository.setTask(14, ChallengeTask.prayer, true),
      throwsStateError,
    );
    await expectLater(
      repository.setTask(16, ChallengeTask.prayer, true),
      throwsStateError,
    );
    await repository.setTask(15, ChallengeTask.prayer, true);

    expect(await repository.watchTaskRecords(challenge.id).first, [
      TaskRecord(dayIndex: 15, task: ChallengeTask.prayer, done: true),
    ]);
  });

  test('day 30 can reach completion and day 31 locks editing', () async {
    final challenge = repository.seedActiveChallenge(
      startDate: DateTime(2026, 11, 6),
    );
    now = DateTime(2026, 12, 5); // 29 elapsed days → day 30

    for (final task in ChallengeTask.values) {
      await repository.setTask(30, task, true);
    }

    final records = await repository.watchTaskRecords(challenge.id).first;
    expect(records, hasLength(5));
    expect(
      challengeIsComplete(challenge.startDate, records, () => now),
      isTrue,
    );

    now = DateTime(2026, 12, 6, 0); // day 31
    await expectLater(
      repository.setTask(30, ChallengeTask.prayer, false),
      throwsStateError,
    );
    expect(await repository.watchTaskRecords(challenge.id).first, hasLength(5));
  });

  test('unknown challenge ids stream an empty record list', () async {
    expect(await repository.watchTaskRecords('missing').first, isEmpty);
  });

  test('seeded records bypass the current-day restriction', () async {
    final challenge = repository.seedActiveChallenge(
      startDate: DateTime(2026, 12, 5),
      records: const [
        TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: true),
        TaskRecord(dayIndex: 3, task: ChallengeTask.azkar, done: true),
      ],
    );

    expect(await repository.watchTaskRecords(challenge.id).first, hasLength(2));
  });

  test('watchActiveChallenge emits start and end changes', () async {
    final emissions = <Challenge?>[];
    final subscription = repository.watchActiveChallenge().listen(
      emissions.add,
    );
    await pumpEventQueue();

    final challenge = await repository.startChallenge();
    await pumpEventQueue();
    await repository.endActiveChallenge();
    await pumpEventQueue();
    await subscription.cancel();

    expect(emissions, [null, challenge, null]);
  });

  test('watchTaskRecords emits after each explicit change', () async {
    final challenge = await repository.startChallenge();
    final emissions = <List<TaskRecord>>[];
    final subscription = repository
        .watchTaskRecords(challenge.id)
        .listen(emissions.add);
    await pumpEventQueue();

    await repository.setTask(1, ChallengeTask.prayer, true);
    await pumpEventQueue();
    await repository.setTask(1, ChallengeTask.quran, true);
    await pumpEventQueue();
    await subscription.cancel();

    expect(emissions, hasLength(3));
    expect(emissions.first, isEmpty);
    expect(emissions[1].single.task, ChallengeTask.prayer);
    expect(emissions.last.map((record) => record.task), [
      ChallengeTask.prayer,
      ChallengeTask.quran,
    ]);
  });
}
