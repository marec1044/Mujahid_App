import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/data/remote/journey_firestore_mapper.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/entities/journey_status.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';

void main() {
  final startedAt = DateTime(2026, 12, 7, 20, 15);
  final updatedAt = DateTime(2026, 12, 7, 20, 20);

  group('journey document mapping', () {
    test('writes exactly the agreed fields', () {
      final data = journeyToData(
        id: 'journey-1',
        battleType: BattleType.dailyQuran,
        startedAt: startedAt,
        updatedAt: updatedAt,
      );

      expect(data.keys, {
        JourneyFirestoreFields.id,
        JourneyFirestoreFields.battleType,
        JourneyFirestoreFields.startedAt,
        JourneyFirestoreFields.endedAt,
        JourneyFirestoreFields.updatedAt,
      });
      expect(data[JourneyFirestoreFields.id], 'journey-1');
      expect(data[JourneyFirestoreFields.battleType], 'dailyQuran');
      expect(
        data[JourneyFirestoreFields.startedAt],
        Timestamp.fromDate(startedAt),
      );
      expect(data[JourneyFirestoreFields.endedAt], isNull);
      expect(
        data[JourneyFirestoreFields.updatedAt],
        Timestamp.fromDate(updatedAt),
      );
    });

    test('reads an active journey and derives its local start date', () {
      final journey = journeyFromData(
        'journey-1',
        journeyToData(
          id: 'journey-1',
          battleType: BattleType.wakeForFajr,
          startedAt: startedAt,
          updatedAt: updatedAt,
        ),
      );

      expect(journey, isNotNull);
      expect(journey!.id, 'journey-1');
      expect(journey.battleType, BattleType.wakeForFajr);
      expect(journey.status, JourneyStatus.active);
      expect(journey.startedAt, startedAt);
      expect(journey.startDate, DateTime(2026, 12, 7));
      expect(journey.endedAt, isNull);
    });

    test('reads an ended journey from endedAt', () {
      final endedAt = DateTime(2026, 12, 9, 8);
      final journey = journeyFromData(
        'journey-1',
        journeyToData(
          id: 'journey-1',
          battleType: BattleType.morningEveningAdhkar,
          startedAt: startedAt,
          updatedAt: endedAt,
          endedAt: endedAt,
        ),
      );

      expect(journey!.status, JourneyStatus.ended);
      expect(journey.endedAt, endedAt);
    });

    test('ended update touches only lifecycle fields', () {
      final endedAt = DateTime(2026, 12, 9, 8);
      final data = journeyEndedData(endedAt);

      expect(data.keys, {
        JourneyFirestoreFields.endedAt,
        JourneyFirestoreFields.updatedAt,
      });
      expect(data[JourneyFirestoreFields.endedAt], Timestamp.fromDate(endedAt));
      expect(
        data[JourneyFirestoreFields.updatedAt],
        Timestamp.fromDate(endedAt),
      );
    });

    test('rejects malformed documents instead of throwing', () {
      expect(journeyFromData('x', const {}), isNull);
      expect(
        journeyFromData('x', const {
          JourneyFirestoreFields.battleType: 'notARealBattle',
          JourneyFirestoreFields.startedAt: null,
        }),
        isNull,
      );
    });
  });

  group('day record mapping', () {
    test('writes the agreed day-record fields', () {
      final data = journeyDayRecordToData(
        journeyId: 'journey-1',
        dateKey: '2026-12-07',
        answer: DayAnswerValue.completed,
        updatedAt: updatedAt,
      );

      expect(data.keys, {
        JourneyFirestoreFields.journeyId,
        JourneyFirestoreFields.date,
        JourneyFirestoreFields.status,
        JourneyFirestoreFields.updatedAt,
      });
      expect(data[JourneyFirestoreFields.journeyId], 'journey-1');
      expect(data[JourneyFirestoreFields.date], '2026-12-07');
      expect(
        data[JourneyFirestoreFields.status],
        JourneyFirestoreStatus.completed,
      );
      expect(
        data[JourneyFirestoreFields.updatedAt],
        Timestamp.fromDate(updatedAt),
      );
    });

    test('round-trips completed and missed answers', () {
      final completed = journeyDayAnswerFromData(
        '2026-12-07',
        journeyDayRecordToData(
          journeyId: 'journey-1',
          dateKey: '2026-12-07',
          answer: DayAnswerValue.completed,
          updatedAt: updatedAt,
        ),
      );
      final missed = journeyDayAnswerFromData(
        '2026-12-08',
        journeyDayRecordToData(
          journeyId: 'journey-1',
          dateKey: '2026-12-08',
          answer: DayAnswerValue.missed,
          updatedAt: updatedAt,
        ),
      );

      expect(
        completed,
        DayAnswer(
          date: DateTime(2026, 12, 7),
          answer: DayAnswerValue.completed,
        ),
      );
      expect(
        missed,
        DayAnswer(date: DateTime(2026, 12, 8), answer: DayAnswerValue.missed),
      );
    });

    test('ignores malformed day records', () {
      expect(
        journeyDayAnswerFromData('not-a-date', const {
          JourneyFirestoreFields.status: 'completed',
        }),
        isNull,
      );
      expect(
        journeyDayAnswerFromData('2026-12-07', const {
          JourneyFirestoreFields.status: 'unknown',
        }),
        isNull,
      );
    });
  });

  group('local date handling', () {
    test('formats and parses the local yyyy-MM-dd key', () {
      expect(journeyDateKey(DateTime(2026, 1, 2, 23, 59)), '2026-01-02');
      expect(journeyDateFromKey('2026-01-02'), DateTime(2026, 1, 2));
      expect(journeyDateFromKey('2026-1-2'), isNull);
      expect(journeyDateFromKey('2026-02-30'), isNull);
    });

    test('uses the local calendar date of a Timestamp', () {
      final timestamp = Timestamp.fromDate(DateTime(2026, 12, 7, 23, 45));
      expect(journeyLocalDate(timestamp), DateTime(2026, 12, 7));
      expect(journeyDateKey(journeyLocalDate(timestamp)), '2026-12-07');
    });

    test('day record path keeps the date as the deterministic document id', () {
      final dateKey = journeyDateKey(DateTime(2026, 12, 7));

      expect(
        JourneyFirestorePaths.dayRecordPath(
          uid: 'user-1',
          journeyId: 'journey-1',
          dateKey: dateKey,
        ),
        'users/user-1/journeys/journey-1/journey_day_records/2026-12-07',
      );
    });

    test('date key matches journeyDateOnly used by the domain', () {
      final now = DateTime(2026, 12, 7, 22, 10);
      expect(journeyDateKey(now), journeyDateKey(journeyDateOnly(now)));
    });
  });
}
