import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../app/app_bootstrap.dart';
import '../../domain/challenge_constants.dart';
import '../../domain/entities/challenge.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/services/challenge_derived.dart';
import '../remote/challenge_firestore_mapper.dart';

/// Firestore-backed [ChallengeRepository].
///
/// All writes go through the Firestore SDK, so offline writes are queued and
/// replayed by the SDK itself. There is no custom sync layer here.
///
/// `FirebaseFirestore.instance` is never touched during construction. The
/// first repository call waits for [AppBootstrap.ready] and only then resolves
/// the Firestore instance.
class FirestoreChallengeRepository implements ChallengeRepository {
  FirestoreChallengeRepository({
    required this.uid,
    FirebaseFirestore? firestore,
    ChallengeClock? clock,
  }) : _firestoreOverride = firestore,
       _clock = clock ?? DateTime.now;

  /// The signed-in user whose private challenge is read and written.
  final String uid;

  final FirebaseFirestore? _firestoreOverride;
  final ChallengeClock _clock;

  Future<FirebaseFirestore>? _firestoreFuture;

  Future<FirebaseFirestore> _firestore() {
    return _firestoreFuture ??= _resolveFirestore();
  }

  Future<FirebaseFirestore> _resolveFirestore() async {
    final override = _firestoreOverride;
    if (override != null) return override;
    await AppBootstrap.ready;
    return FirebaseFirestore.instance;
  }

  @override
  Stream<Challenge?> watchActiveChallenge() async* {
    final firestore = await _firestore();
    yield* ChallengeFirestorePaths.activeChallengeQuery(
      firestore,
      uid,
    ).snapshots().map(_challengeFromSnapshot);
  }

  @override
  Future<Challenge> startChallenge() async {
    final firestore = await _firestore();
    final now = _clock();
    final previous = await _activeChallenge(firestore);
    final challenges = ChallengeFirestorePaths.challengesOf(firestore, uid);
    final reference = challenges.doc();
    final challenge = Challenge(
      id: reference.id,
      status: ChallengeStatus.active,
      startedAt: now,
      startDate: challengeDateOnly(now),
    );

    // One batch so the previous challenge is closed and the new one is
    // created atomically, while still working offline.
    final batch = firestore.batch();
    if (previous != null) {
      batch.update(
        challenges.doc(previous.id),
        challengeStatusData(ChallengeStatus.abandoned, now),
      );
    }
    batch.set(
      reference,
      challengeToData(id: challenge.id, startedAt: now, updatedAt: now),
    );
    await batch.commit();
    return challenge;
  }

  @override
  Future<void> endActiveChallenge() async {
    final firestore = await _firestore();
    final challenges = ChallengeFirestorePaths.challengesOf(firestore, uid);
    final active = await challenges
        .where(
          ChallengeFirestoreFields.status,
          isEqualTo: ChallengeFirestoreStatus.active,
        )
        .get();
    if (active.docs.isEmpty) {
      throw StateError('Cannot end a challenge when none is active.');
    }

    // Older versions or concurrent devices can leave multiple active runs.
    // Close all of them so an older run cannot reappear after ending the latest.
    // Keep each batch within Firestore's 500-write limit.
    for (var offset = 0; offset < active.docs.length; offset += 500) {
      final batch = firestore.batch();
      for (final doc in active.docs.skip(offset).take(500)) {
        batch.update(
          doc.reference,
          challengeStatusData(ChallengeStatus.abandoned, _clock()),
        );
      }
      await batch.commit();
    }
  }

  @override
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done) async {
    final firestore = await _firestore();
    final active = await _activeChallenge(firestore);
    if (active == null) {
      throw StateError('Cannot update a task without an active challenge.');
    }
    if (dayIndex < 1 || dayIndex > kChallengeDayCount) {
      throw RangeError.range(dayIndex, 1, kChallengeDayCount, 'dayIndex');
    }
    if (!challengeCanEditToday(active.startDate, _clock)) {
      throw StateError('The challenge day is no longer editable.');
    }
    if (dayIndex != challengeCurrentDay(active.startDate, _clock)) {
      throw StateError('Only the current challenge day can be edited.');
    }

    // The deterministic id and merge make a repeat write idempotent.
    await ChallengeFirestorePaths.taskRecordOf(
      firestore,
      uid,
      active.id,
      dayIndex,
      task,
    ).set(
      taskRecordToData(
        challengeId: active.id,
        dayIndex: dayIndex,
        task: task,
        done: done,
        updatedAt: _clock(),
      ),
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId) async* {
    final firestore = await _firestore();
    yield* ChallengeFirestorePaths.taskRecordsOf(
      firestore,
      uid,
      challengeId,
    ).orderBy(ChallengeFirestoreFields.dayIndex).snapshots().map((snapshot) {
      final records = <TaskRecord>[];
      for (final document in snapshot.docs) {
        final record = taskRecordFromData(document.id, document.data());
        if (record != null) records.add(record);
      }
      // Firestore orders by day only; finish with the domain's task order.
      records.sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        if (byDay != 0) return byDay;
        return a.task.index.compareTo(b.task.index);
      });
      return List<TaskRecord>.unmodifiable(records);
    });
  }

  Future<Challenge?> _activeChallenge(FirebaseFirestore firestore) async {
    final snapshot = await ChallengeFirestorePaths.activeChallengeQuery(
      firestore,
      uid,
    ).get();
    return _challengeFromSnapshot(snapshot);
  }

  Challenge? _challengeFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (snapshot.docs.isEmpty) return null;
    final document = snapshot.docs.first;
    return challengeFromData(document.id, document.data());
  }
}
