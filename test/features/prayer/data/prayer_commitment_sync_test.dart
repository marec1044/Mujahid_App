import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/data/repositories/fake_challenge_repository.dart';
import 'package:mujahid/features/challenge/domain/entities/challenge.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';
import 'package:mujahid/features/challenge/domain/repositories/challenge_repository.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/entities/journey.dart';
import 'package:mujahid/features/journey/domain/repositories/journey_repository.dart';
import 'package:mujahid/features/prayer/data/prayer_commitment_sync.dart';

class _ThrowingChallengeRepository implements ChallengeRepository {
  @override
  Stream<Challenge?> watchActiveChallenge() =>
      Stream<Challenge?>.error(StateError('challenge offline'));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _ThrowingJourneyRepository implements JourneyRepository {
  @override
  Stream<Journey?> watchActiveJourney() =>
      Stream<Journey?>.error(StateError('journey offline'));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 19, 10, 30);

  late FakeChallengeRepository challenge;
  late FakeJourneyRepository journey;

  setUp(() {
    challenge = FakeChallengeRepository(clock: () => now)
      ..seedActiveChallenge(startDate: now);
    journey = FakeJourneyRepository(
      clock: () => now,
    )..seedActiveJourney(battleType: BattleType.maintainPrayer, startDate: now);
  });

  tearDown(() {
    challenge.dispose();
    journey.dispose();
  });

  test(
    'mirrors today\'s complete prayer log to challenge and journey',
    () async {
      await PrayerCommitmentSync.sync(
        uid: 'test-user',
        day: now,
        prayers: const [true, true, true, true, true],
        challengeRepository: challenge,
        journeyRepository: journey,
        now: now,
      );

      final activeChallenge = (await challenge.watchActiveChallenge().first)!;
      final records = await challenge
          .watchTaskRecords(activeChallenge.id)
          .first;
      expect(records, hasLength(1));
      expect(records.single.dayIndex, 1);
      expect(records.single.task, ChallengeTask.prayer);
      expect(records.single.done, isTrue);

      final activeJourney = (await journey.watchActiveJourney().first)!;
      final answers = await journey.watchDayAnswers(activeJourney.id).first;
      expect(answers, hasLength(1));
      expect(answers.single.date, DateTime(2026, 12, 19));
      expect(answers.single.answer, DayAnswerValue.completed);
    },
  );

  test('a partial prayer log marks both commitments unfinished', () async {
    await PrayerCommitmentSync.sync(
      uid: 'test-user',
      day: now,
      prayers: const [true, true, false, true, true],
      challengeRepository: challenge,
      journeyRepository: journey,
      now: now,
    );

    final activeChallenge = (await challenge.watchActiveChallenge().first)!;
    final records = await challenge.watchTaskRecords(activeChallenge.id).first;
    expect(records.single.done, isFalse);

    final activeJourney = (await journey.watchActiveJourney().first)!;
    final answers = await journey.watchDayAnswers(activeJourney.id).first;
    expect(answers.single.answer, DayAnswerValue.missed);
  });

  test(
    'toggling back updates the existing record instead of duplicating',
    () async {
      await PrayerCommitmentSync.sync(
        uid: 'test-user',
        day: now,
        prayers: const [true, true, true, true, true],
        challengeRepository: challenge,
        journeyRepository: journey,
        now: now,
      );
      await PrayerCommitmentSync.sync(
        uid: 'test-user',
        day: now,
        prayers: const [true, false, true, true, true],
        challengeRepository: challenge,
        journeyRepository: journey,
        now: now,
      );

      final activeChallenge = (await challenge.watchActiveChallenge().first)!;
      final records = await challenge
          .watchTaskRecords(activeChallenge.id)
          .first;
      expect(records, hasLength(1));
      expect(records.single.done, isFalse);

      final activeJourney = (await journey.watchActiveJourney().first)!;
      final answers = await journey.watchDayAnswers(activeJourney.id).first;
      expect(answers, hasLength(1));
      expect(answers.single.answer, DayAnswerValue.missed);
    },
  );

  test('a different day never overwrites today\'s journey answer', () async {
    final yesterday = now.subtract(const Duration(days: 1));

    await PrayerCommitmentSync.sync(
      uid: 'test-user',
      day: yesterday,
      prayers: const [true, true, true, true, true],
      challengeRepository: challenge,
      journeyRepository: journey,
      now: now,
    );

    final activeChallenge = (await challenge.watchActiveChallenge().first)!;
    expect(await challenge.watchTaskRecords(activeChallenge.id).first, isEmpty);

    final activeJourney = (await journey.watchActiveJourney().first)!;
    expect(await journey.watchDayAnswers(activeJourney.id).first, isEmpty);
  });

  test('a challenge failure does not block mirroring the journey', () async {
    final failingChallenge = _ThrowingChallengeRepository();

    await expectLater(
      PrayerCommitmentSync.sync(
        uid: 'test-user',
        day: now,
        prayers: const [true, true, true, true, true],
        challengeRepository: failingChallenge,
        journeyRepository: journey,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );

    final activeJourney = (await journey.watchActiveJourney().first)!;
    final answers = await journey.watchDayAnswers(activeJourney.id).first;
    expect(answers, hasLength(1));
    expect(answers.single.answer, DayAnswerValue.completed);
  });

  test('a journey failure does not block mirroring the challenge', () async {
    final failingJourney = _ThrowingJourneyRepository();

    await expectLater(
      PrayerCommitmentSync.sync(
        uid: 'test-user',
        day: now,
        prayers: const [true, true, true, true, true],
        challengeRepository: challenge,
        journeyRepository: failingJourney,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );

    final activeChallenge = (await challenge.watchActiveChallenge().first)!;
    final records = await challenge.watchTaskRecords(activeChallenge.id).first;
    expect(records.single.task, ChallengeTask.prayer);
    expect(records.single.done, isTrue);
  });

  test('does nothing when there is no active journey or challenge', () async {
    final emptyChallenge = FakeChallengeRepository(clock: () => now);
    final emptyJourney = FakeJourneyRepository(clock: () => now);
    addTearDown(emptyChallenge.dispose);
    addTearDown(emptyJourney.dispose);

    await PrayerCommitmentSync.sync(
      uid: 'test-user',
      day: now,
      prayers: const [true, true, true, true, true],
      challengeRepository: emptyChallenge,
      journeyRepository: emptyJourney,
      now: now,
    );

    expect(await emptyChallenge.watchActiveChallenge().first, isNull);
    expect(await emptyJourney.watchActiveJourney().first, isNull);
  });
}
