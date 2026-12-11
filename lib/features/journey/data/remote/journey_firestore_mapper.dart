import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/entities/journey_status.dart';
import '../../domain/services/journey_derived.dart';

/// The single place that knows the Journey Firestore layout.
///
/// Document paths and field names must not be repeated outside this file.
/// The schema is:
///
/// `users/{uid}/journeys/{journeyId}`
/// - `id`, `battleType`, `startedAt`, `endedAt`, `updatedAt`
///
/// `users/{uid}/journeys/{journeyId}/journey_day_records/{yyyy-MM-dd}`
/// - `journeyId`, `date`, `status`, `updatedAt`
abstract final class JourneyFirestorePaths {
  static const String usersCollection = 'users';
  static const String journeysCollection = 'journeys';
  static const String dayRecordsCollection = 'journey_day_records';

  static CollectionReference<Map<String, dynamic>> journeysOf(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return firestore
        .collection(usersCollection)
        .doc(uid)
        .collection(journeysCollection);
  }

  static CollectionReference<Map<String, dynamic>> dayRecordsOf(
    FirebaseFirestore firestore,
    String uid,
    String journeyId,
  ) {
    return journeysOf(
      firestore,
      uid,
    ).doc(journeyId).collection(dayRecordsCollection);
  }

  static DocumentReference<Map<String, dynamic>> dayRecordOf(
    FirebaseFirestore firestore,
    String uid,
    String journeyId,
    String dateKey,
  ) {
    return dayRecordsOf(firestore, uid, journeyId).doc(dateKey);
  }

  /// Active journey = no `endedAt`, newest `startedAt` first, one document.
  static Query<Map<String, dynamic>> activeJourneyQuery(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return journeysOf(firestore, uid)
        .where(JourneyFirestoreFields.endedAt, isNull: true)
        .orderBy(JourneyFirestoreFields.startedAt, descending: true)
        .limit(1);
  }

  /// Path-only helper for tests and diagnostics.
  static String dayRecordPath({
    required String uid,
    required String journeyId,
    required String dateKey,
  }) {
    return '$usersCollection/$uid/$journeysCollection/$journeyId/'
        '$dayRecordsCollection/$dateKey';
  }
}

/// Field names used by the Journey Firestore schema.
abstract final class JourneyFirestoreFields {
  static const String id = 'id';
  static const String battleType = 'battleType';
  static const String startedAt = 'startedAt';
  static const String endedAt = 'endedAt';
  static const String updatedAt = 'updatedAt';

  static const String journeyId = 'journeyId';
  static const String date = 'date';
  static const String status = 'status';
}

/// Day-record status strings agreed with the backend.
abstract final class JourneyFirestoreStatus {
  static const String completed = 'completed';
  static const String missed = 'missed';
}

/// The one shared local-date conversion used by every Journey mapping.
DateTime journeyLocalDate(Timestamp timestamp) =>
    journeyDateOnly(timestamp.toDate());

/// Local `yyyy-MM-dd` key, also used as the day-record document id.
String journeyDateKey(DateTime value) {
  final date = journeyDateOnly(value);
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// Parses a local `yyyy-MM-dd` key. Returns null when [key] is not that shape.
DateTime? journeyDateFromKey(String key) {
  final parsed = DateTime.tryParse(key);
  if (parsed == null) return null;
  final local = journeyDateOnly(parsed);
  return journeyDateKey(local) == key ? local : null;
}

/// Maps a journey document to the domain entity.
///
/// Returns null when a required field is missing or malformed, so a single bad
/// document cannot crash the stream.
Journey? journeyFromData(String documentId, Map<String, dynamic> data) {
  final battleTypeRaw = data[JourneyFirestoreFields.battleType];
  final startedAtRaw = data[JourneyFirestoreFields.startedAt];
  final endedAtRaw = data[JourneyFirestoreFields.endedAt];
  if (battleTypeRaw is! String || startedAtRaw is! Timestamp) return null;
  if (endedAtRaw != null && endedAtRaw is! Timestamp) return null;

  final battleType = _battleTypeFromName(battleTypeRaw);
  if (battleType == null) return null;

  final startedAt = startedAtRaw.toDate();
  final endedAt = endedAtRaw is Timestamp ? endedAtRaw.toDate() : null;
  final idRaw = data[JourneyFirestoreFields.id];

  return Journey(
    id: idRaw is String && idRaw.isNotEmpty ? idRaw : documentId,
    battleType: battleType,
    status: endedAt == null ? JourneyStatus.active : JourneyStatus.ended,
    startedAt: startedAt,
    startDate: journeyLocalDate(startedAtRaw),
    endedAt: endedAt,
  );
}

/// Builds the full journey document for a new journey.
Map<String, Object?> journeyToData({
  required String id,
  required BattleType battleType,
  required DateTime startedAt,
  required DateTime updatedAt,
  DateTime? endedAt,
}) {
  return {
    JourneyFirestoreFields.id: id,
    JourneyFirestoreFields.battleType: battleType.name,
    JourneyFirestoreFields.startedAt: Timestamp.fromDate(startedAt),
    JourneyFirestoreFields.endedAt: endedAt == null
        ? null
        : Timestamp.fromDate(endedAt),
    JourneyFirestoreFields.updatedAt: Timestamp.fromDate(updatedAt),
  };
}

/// Only the fields changed when a journey is ended.
///
/// Kept as a partial update so the rest of the document is not rewritten.
Map<String, Object?> journeyEndedData(DateTime endedAt) {
  return {
    JourneyFirestoreFields.endedAt: Timestamp.fromDate(endedAt),
    JourneyFirestoreFields.updatedAt: Timestamp.fromDate(endedAt),
  };
}

/// Maps a day-record document to the domain entity.
DayAnswer? journeyDayAnswerFromData(
  String documentId,
  Map<String, dynamic> data,
) {
  final dateRaw = data[JourneyFirestoreFields.date];
  final dateKey = dateRaw is String && dateRaw.isNotEmpty
      ? dateRaw
      : documentId;
  final date = journeyDateFromKey(dateKey);
  final answer = _dayAnswerFromStatus(data[JourneyFirestoreFields.status]);
  if (date == null || answer == null) return null;
  return DayAnswer(date: date, answer: answer);
}

/// Builds a day-record document, written with merge so the id stays stable.
Map<String, Object?> journeyDayRecordToData({
  required String journeyId,
  required String dateKey,
  required DayAnswerValue answer,
  required DateTime updatedAt,
}) {
  return {
    JourneyFirestoreFields.journeyId: journeyId,
    JourneyFirestoreFields.date: dateKey,
    JourneyFirestoreFields.status: answer == DayAnswerValue.completed
        ? JourneyFirestoreStatus.completed
        : JourneyFirestoreStatus.missed,
    JourneyFirestoreFields.updatedAt: Timestamp.fromDate(updatedAt),
  };
}

BattleType? _battleTypeFromName(String name) {
  for (final value in BattleType.values) {
    if (value.name == name) return value;
  }
  return null;
}

DayAnswerValue? _dayAnswerFromStatus(Object? raw) {
  return switch (raw) {
    JourneyFirestoreStatus.completed => DayAnswerValue.completed,
    JourneyFirestoreStatus.missed => DayAnswerValue.missed,
    _ => null,
  };
}
