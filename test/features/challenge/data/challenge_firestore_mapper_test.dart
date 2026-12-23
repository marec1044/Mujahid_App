import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/data/remote/challenge_firestore_mapper.dart';
import 'package:mujahid/features/challenge/domain/entities/challenge.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';

void main() {
  final startedAt = DateTime(2026, 12, 7, 20, 15);
  final updatedAt = DateTime(2026, 12, 7, 20, 20);

  group('challenge document mapping', () {
    test('writes exactly the agreed fields', () {
      final data = challengeToData(
        id: 'challenge-1',
        startedAt: startedAt,
        updatedAt: updatedAt,
      );

      expect(data.keys, {
        ChallengeFirestoreFields.id,
        ChallengeFirestoreFields.startedAt,
        ChallengeFirestoreFields.status,
        ChallengeFirestoreFields.updatedAt,
      });
      expect(data[ChallengeFirestoreFields.id], 'challenge-1');
      expect(
        data[ChallengeFirestoreFields.startedAt],
        Timestamp.fromDate(startedAt),
      );
      expect(data[ChallengeFirestoreFields.status], 'active');
      expect(
        data[ChallengeFirestoreFields.updatedAt],
        Timestamp.fromDate(updatedAt),
      );
    });

    test('reads an active challenge and derives its local start date', () {
      final challenge = challengeFromData(
        'challenge-1',
        challengeToData(
          id: 'challenge-1',
          startedAt: startedAt,
          updatedAt: updatedAt,
        ),
      );

      expect(challenge, isNotNull);
      expect(challenge!.id, 'challenge-1');
      expect(challenge.status, ChallengeStatus.active);
      expect(challenge.startedAt, startedAt);
      expect(challenge.startDate, DateTime(2026, 12, 7));
    });

    test('reads every stored status', () {
      for (final status in ChallengeStatus.values) {
        final challenge = challengeFromData(
          'challenge-1',
          challengeToData(
            id: 'challenge-1',
            startedAt: startedAt,
            updatedAt: updatedAt,
            status: status,
          ),
        );
        expect(challenge!.status, status);
      }
    });

    test('status update touches only lifecycle fields', () {
      final data = challengeStatusData(ChallengeStatus.abandoned, updatedAt);

      expect(data.keys, {
        ChallengeFirestoreFields.status,
        ChallengeFirestoreFields.updatedAt,
      });
      expect(data[ChallengeFirestoreFields.status], 'cancelled');
      expect(
        data[ChallengeFirestoreFields.updatedAt],
        Timestamp.fromDate(updatedAt),
      );
    });

    test('accepts both current and legacy ended statuses', () {
      expect(challengeStatusFromValue('cancelled'), ChallengeStatus.abandoned);
      expect(challengeStatusFromValue('abandoned'), ChallengeStatus.abandoned);
    });

    test('rejects malformed challenge documents instead of throwing', () {
      expect(challengeFromData('x', const {}), isNull);
      expect(
        challengeFromData('x', const {
          ChallengeFirestoreFields.status: 'active',
          ChallengeFirestoreFields.startedAt: null,
        }),
        isNull,
      );
      expect(
        challengeFromData('x', const {
          ChallengeFirestoreFields.status: 'unknown',
        }),
        isNull,
      );
    });
  });

  group('task record mapping', () {
    test('writes exactly the agreed fields', () {
      final data = taskRecordToData(
        challengeId: 'challenge-1',
        dayIndex: 7,
        task: ChallengeTask.prayer,
        done: true,
        updatedAt: updatedAt,
      );

      expect(data.keys, {
        ChallengeFirestoreFields.challengeId,
        ChallengeFirestoreFields.dayIndex,
        ChallengeFirestoreFields.taskKey,
        ChallengeFirestoreFields.done,
        ChallengeFirestoreFields.source,
        ChallengeFirestoreFields.updatedAt,
      });
      expect(data[ChallengeFirestoreFields.challengeId], 'challenge-1');
      expect(data[ChallengeFirestoreFields.dayIndex], 7);
      expect(data[ChallengeFirestoreFields.taskKey], 'prayer');
      expect(data[ChallengeFirestoreFields.done], isTrue);
      expect(data[ChallengeFirestoreFields.source], 'manual');
      expect(
        data[ChallengeFirestoreFields.updatedAt],
        Timestamp.fromDate(updatedAt),
      );
    });

    test('maps every domain task to its agreed key', () {
      const expected = {
        ChallengeTask.prayer: 'prayer',
        ChallengeTask.quran: 'quran',
        ChallengeTask.azkar: 'azkar',
        ChallengeTask.goodDeed: 'good_deed',
        ChallengeTask.personalJihad: 'personal_jihad',
      };

      for (final entry in expected.entries) {
        expect(challengeTaskKey(entry.key), entry.value);
        expect(challengeTaskFromKey(entry.value), entry.key);
      }
    });

    test('round-trips done state and source', () {
      final record = taskRecordFromData(
        '07_personal_jihad',
        taskRecordToData(
          challengeId: 'challenge-1',
          dayIndex: 7,
          task: ChallengeTask.personalJihad,
          done: false,
          updatedAt: updatedAt,
          source: ChallengeTaskSource.prayerLog,
        ),
      );

      expect(
        record,
        const TaskRecord(
          dayIndex: 7,
          task: ChallengeTask.personalJihad,
          done: false,
          source: ChallengeTaskSource.prayerLog,
        ),
      );
    });

    test('unknown source falls back to manual', () {
      final record = taskRecordFromData(
        '05_quran',
        taskRecordToData(
          challengeId: 'challenge-1',
          dayIndex: 5,
          task: ChallengeTask.quran,
          done: true,
          updatedAt: updatedAt,
        )..[ChallengeFirestoreFields.source] = 'legacy',
      );

      expect(record!.source, ChallengeTaskSource.manual);
    });

    test('rejects malformed task records', () {
      expect(taskRecordFromData('x', const {}), isNull);
      expect(
        taskRecordFromData('x', const {
          ChallengeFirestoreFields.dayIndex: 0,
          ChallengeFirestoreFields.taskKey: 'prayer',
          ChallengeFirestoreFields.done: true,
        }),
        isNull,
      );
      expect(
        taskRecordFromData('x', const {
          ChallengeFirestoreFields.dayIndex: 7,
          ChallengeFirestoreFields.taskKey: 'unknown',
          ChallengeFirestoreFields.done: true,
        }),
        isNull,
      );
    });
  });

  group('deterministic record ids', () {
    test('pads the day and uses the agreed task key', () {
      expect(challengeTaskRecordId(7, ChallengeTask.prayer), '07_prayer');
      expect(challengeTaskRecordId(1, ChallengeTask.azkar), '01_azkar');
      expect(challengeTaskRecordId(30, ChallengeTask.goodDeed), '30_good_deed');
    });

    test('write path targets challenge_task_records/07_prayer', () {
      expect(
        ChallengeFirestorePaths.taskRecordPath(
          uid: 'user-1',
          challengeId: 'challenge-1',
          dayIndex: 7,
          task: ChallengeTask.prayer,
        ),
        'users/user-1/challenges/challenge-1/'
        'challenge_task_records/07_prayer',
      );
    });
  });
}
