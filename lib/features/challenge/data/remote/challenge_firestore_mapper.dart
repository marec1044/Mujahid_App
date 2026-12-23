import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/challenge.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/services/challenge_derived.dart';

/// The single place that knows the Challenge Firestore layout.
///
/// Document paths and field names must not be repeated outside this file.
/// The schema is:
///
/// `users/{uid}/challenges/{challengeId}`
/// - `id`, `startedAt`, `status`, `updatedAt`
///
/// `users/{uid}/challenges/{challengeId}/challenge_task_records/{recordId}`
/// - `challengeId`, `dayIndex`, `taskKey`, `done`, `source`, `updatedAt`
///
/// The record id is deterministic: `{dayIndex}_{taskKey}`, with a zero-padded
/// day, for example `07_prayer`.
abstract final class ChallengeFirestorePaths {
  static const String usersCollection = 'users';
  static const String challengesCollection = 'challenges';
  static const String taskRecordsCollection = 'challenge_task_records';

  static CollectionReference<Map<String, dynamic>> challengesOf(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return firestore
        .collection(usersCollection)
        .doc(uid)
        .collection(challengesCollection);
  }

  static CollectionReference<Map<String, dynamic>> taskRecordsOf(
    FirebaseFirestore firestore,
    String uid,
    String challengeId,
  ) {
    return challengesOf(
      firestore,
      uid,
    ).doc(challengeId).collection(taskRecordsCollection);
  }

  static DocumentReference<Map<String, dynamic>> taskRecordOf(
    FirebaseFirestore firestore,
    String uid,
    String challengeId,
    int dayIndex,
    ChallengeTask task,
  ) {
    return taskRecordsOf(
      firestore,
      uid,
      challengeId,
    ).doc(challengeTaskRecordId(dayIndex, task));
  }

  /// Active challenge = `status == 'active'`, newest `startedAt` first.
  static Query<Map<String, dynamic>> activeChallengeQuery(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return challengesOf(firestore, uid)
        .where(
          ChallengeFirestoreFields.status,
          isEqualTo: ChallengeFirestoreStatus.active,
        )
        .orderBy(ChallengeFirestoreFields.startedAt, descending: true)
        .limit(1);
  }

  /// Path-only helper for tests and diagnostics.
  static String taskRecordPath({
    required String uid,
    required String challengeId,
    required int dayIndex,
    required ChallengeTask task,
  }) {
    return '$usersCollection/$uid/$challengesCollection/$challengeId/'
        '$taskRecordsCollection/${challengeTaskRecordId(dayIndex, task)}';
  }
}

/// Field names used by the Challenge Firestore schema.
abstract final class ChallengeFirestoreFields {
  static const String id = 'id';
  static const String startedAt = 'startedAt';
  static const String status = 'status';
  static const String updatedAt = 'updatedAt';

  static const String challengeId = 'challengeId';
  static const String dayIndex = 'dayIndex';
  static const String taskKey = 'taskKey';
  static const String done = 'done';
  static const String source = 'source';
}

/// Challenge lifecycle strings agreed with the backend.
abstract final class ChallengeFirestoreStatus {
  static const String active = 'active';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';

  /// Retained for challenges written by older app versions.
  static const String abandoned = 'abandoned';
}

/// Task strings agreed with the backend. These are not the enum names.
abstract final class ChallengeFirestoreTaskKey {
  static const String prayer = 'prayer';
  static const String quran = 'quran';
  static const String azkar = 'azkar';
  static const String goodDeed = 'good_deed';
  static const String personalJihad = 'personal_jihad';
}

/// Explicit-change source strings agreed with the backend.
abstract final class ChallengeFirestoreSource {
  static const String manual = 'manual';
  static const String prayerLog = 'prayer_log';
}

/// The one shared local-date conversion used by Challenge mapping.
DateTime challengeLocalDate(Timestamp timestamp) =>
    challengeDateOnly(timestamp.toDate());

/// Deterministic record id: zero-padded day plus task key, e.g. `07_prayer`.
String challengeTaskRecordId(int dayIndex, ChallengeTask task) {
  return '${dayIndex.toString().padLeft(2, '0')}_${challengeTaskKey(task)}';
}

/// Maps a challenge document to the domain entity.
///
/// Returns null when a required field is missing or malformed.
Challenge? challengeFromData(String documentId, Map<String, dynamic> data) {
  final startedAtRaw = data[ChallengeFirestoreFields.startedAt];
  final status = challengeStatusFromValue(
    data[ChallengeFirestoreFields.status],
  );
  if (startedAtRaw is! Timestamp || status == null) return null;

  final startedAt = startedAtRaw.toDate();
  final idRaw = data[ChallengeFirestoreFields.id];

  return Challenge(
    id: idRaw is String && idRaw.isNotEmpty ? idRaw : documentId,
    status: status,
    startedAt: startedAt,
    startDate: challengeLocalDate(startedAtRaw),
  );
}

/// Builds the full challenge document for a new challenge.
Map<String, Object?> challengeToData({
  required String id,
  required DateTime startedAt,
  required DateTime updatedAt,
  ChallengeStatus status = ChallengeStatus.active,
}) {
  return {
    ChallengeFirestoreFields.id: id,
    ChallengeFirestoreFields.startedAt: Timestamp.fromDate(startedAt),
    ChallengeFirestoreFields.status: challengeStatusValue(status),
    ChallengeFirestoreFields.updatedAt: Timestamp.fromDate(updatedAt),
  };
}

/// Only the fields changed when a challenge ends or is abandoned.
Map<String, Object?> challengeStatusData(
  ChallengeStatus status,
  DateTime updatedAt,
) {
  return {
    ChallengeFirestoreFields.status: challengeStatusValue(status),
    ChallengeFirestoreFields.updatedAt: Timestamp.fromDate(updatedAt),
  };
}

/// Maps one challenge task record document to the domain entity.
TaskRecord? taskRecordFromData(String documentId, Map<String, dynamic> data) {
  final dayRaw = data[ChallengeFirestoreFields.dayIndex];
  final task = challengeTaskFromKey(data[ChallengeFirestoreFields.taskKey]);
  final doneRaw = data[ChallengeFirestoreFields.done];
  final source =
      challengeSourceFromValue(data[ChallengeFirestoreFields.source]) ??
      ChallengeTaskSource.manual;
  if (dayRaw is! int || task == null || doneRaw is! bool) return null;
  if (dayRaw < 1 || dayRaw > 30) return null;

  // The document id is only a fallback for diagnostics; the stored day wins.
  return TaskRecord(
    dayIndex: dayRaw,
    task: task,
    done: doneRaw,
    source: source,
  );
}

/// Builds one task record, always written with merge so the id is stable.
Map<String, Object?> taskRecordToData({
  required String challengeId,
  required int dayIndex,
  required ChallengeTask task,
  required bool done,
  required DateTime updatedAt,
  ChallengeTaskSource source = ChallengeTaskSource.manual,
}) {
  return {
    ChallengeFirestoreFields.challengeId: challengeId,
    ChallengeFirestoreFields.dayIndex: dayIndex,
    ChallengeFirestoreFields.taskKey: challengeTaskKey(task),
    ChallengeFirestoreFields.done: done,
    ChallengeFirestoreFields.source: challengeSourceValue(source),
    ChallengeFirestoreFields.updatedAt: Timestamp.fromDate(updatedAt),
  };
}

/// Firestore task key for [task].
String challengeTaskKey(ChallengeTask task) {
  return switch (task) {
    ChallengeTask.prayer => ChallengeFirestoreTaskKey.prayer,
    ChallengeTask.quran => ChallengeFirestoreTaskKey.quran,
    ChallengeTask.azkar => ChallengeFirestoreTaskKey.azkar,
    ChallengeTask.goodDeed => ChallengeFirestoreTaskKey.goodDeed,
    ChallengeTask.personalJihad => ChallengeFirestoreTaskKey.personalJihad,
  };
}

/// Domain task for a stored [key], or null when unknown.
ChallengeTask? challengeTaskFromKey(Object? key) {
  return switch (key) {
    ChallengeFirestoreTaskKey.prayer => ChallengeTask.prayer,
    ChallengeFirestoreTaskKey.quran => ChallengeTask.quran,
    ChallengeFirestoreTaskKey.azkar => ChallengeTask.azkar,
    ChallengeFirestoreTaskKey.goodDeed => ChallengeTask.goodDeed,
    ChallengeFirestoreTaskKey.personalJihad => ChallengeTask.personalJihad,
    _ => null,
  };
}

/// Stored status string for [status].
String challengeStatusValue(ChallengeStatus status) {
  return switch (status) {
    ChallengeStatus.active => ChallengeFirestoreStatus.active,
    ChallengeStatus.completed => ChallengeFirestoreStatus.completed,
    ChallengeStatus.abandoned => ChallengeFirestoreStatus.cancelled,
  };
}

/// Domain status for a stored [value], or null when unknown.
ChallengeStatus? challengeStatusFromValue(Object? value) {
  return switch (value) {
    ChallengeFirestoreStatus.active => ChallengeStatus.active,
    ChallengeFirestoreStatus.completed => ChallengeStatus.completed,
    ChallengeFirestoreStatus.cancelled => ChallengeStatus.abandoned,
    ChallengeFirestoreStatus.abandoned => ChallengeStatus.abandoned,
    _ => null,
  };
}

/// Stored source string for [source].
String challengeSourceValue(ChallengeTaskSource source) {
  return switch (source) {
    ChallengeTaskSource.manual => ChallengeFirestoreSource.manual,
    ChallengeTaskSource.prayerLog => ChallengeFirestoreSource.prayerLog,
  };
}

/// Domain source for a stored [value], or null when unknown.
ChallengeTaskSource? challengeSourceFromValue(Object? value) {
  return switch (value) {
    ChallengeFirestoreSource.manual => ChallengeTaskSource.manual,
    ChallengeFirestoreSource.prayerLog => ChallengeTaskSource.prayerLog,
    _ => null,
  };
}
