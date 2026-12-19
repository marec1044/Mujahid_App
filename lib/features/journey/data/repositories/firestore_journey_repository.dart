import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../app/app_bootstrap.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/entities/journey_status.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';
import '../remote/journey_firestore_mapper.dart';

/// Firestore-backed [JourneyRepository].
///
/// All writes go through the Firestore SDK, so offline writes are queued and
/// replayed by the SDK itself. There is no custom sync layer here.
///
/// `FirebaseFirestore.instance` is never touched during construction. The
/// first repository call waits for [AppBootstrap.ready] and only then resolves
/// the Firestore instance.
class FirestoreJourneyRepository implements JourneyRepository {
  FirestoreJourneyRepository({
    required this.uid,
    FirebaseFirestore? firestore,
    JourneyClock? clock,
  }) : _firestoreOverride = firestore,
       _clock = clock ?? DateTime.now;

  /// The signed-in user whose private journey is read and written.
  final String uid;

  final FirebaseFirestore? _firestoreOverride;
  final JourneyClock _clock;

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
  Stream<List<Journey>> watchJourneys() async* {
    final firestore = await _firestore();
    yield* JourneyFirestorePaths.journeysOf(firestore, uid)
        .orderBy(JourneyFirestoreFields.startedAt, descending: true)
        .snapshots()
        .map((snapshot) {
          final journeys = <Journey>[];
          for (final document in snapshot.docs) {
            final journey = journeyFromData(document.id, document.data());
            if (journey != null) journeys.add(journey);
          }
          return List<Journey>.unmodifiable(journeys);
        });
  }

  @override
  Stream<Journey?> watchActiveJourney() async* {
    final firestore = await _firestore();
    yield* JourneyFirestorePaths.activeJourneyQuery(
      firestore,
      uid,
    ).snapshots().map(_journeyFromSnapshot);
  }

  @override
  Future<Journey> startJourney(BattleType battleType) async {
    final firestore = await _firestore();
    final now = _clock();
    final previous = await _activeJourney(firestore);
    final journeys = JourneyFirestorePaths.journeysOf(firestore, uid);
    final reference = journeys.doc();
    final journey = Journey(
      id: reference.id,
      battleType: battleType,
      status: JourneyStatus.active,
      startedAt: now,
      startDate: journeyDateOnly(now),
    );

    // One batch so the previous journey is closed and the new one is created
    // atomically, while still working offline.
    final batch = firestore.batch();
    if (previous != null) {
      batch.update(journeys.doc(previous.id), journeyEndedData(now));
    }
    batch.set(
      reference,
      journeyToData(
        id: journey.id,
        battleType: battleType,
        startedAt: now,
        updatedAt: now,
      ),
    );
    await batch.commit();
    return journey;
  }

  @override
  Future<void> endActiveJourney() async {
    final firestore = await _firestore();
    final active = await _activeJourney(firestore);
    if (active == null) {
      throw StateError('Cannot end a journey when none is active.');
    }

    // Only lifecycle fields change; the document is not rewritten.
    await JourneyFirestorePaths.journeysOf(
      firestore,
      uid,
    ).doc(active.id).update(journeyEndedData(_clock()));
  }

  @override
  Future<void> answerToday(bool completed) async {
    final firestore = await _firestore();
    final active = await _activeJourney(firestore);
    if (active == null) {
      throw StateError('Cannot answer a day without an active journey.');
    }

    final now = _clock();
    final dateKey = journeyDateKey(now);
    // The date itself is the document id, and merge keeps a repeat write on
    // the same day idempotent.
    await JourneyFirestorePaths.dayRecordOf(
      firestore,
      uid,
      active.id,
      dateKey,
    ).set(
      journeyDayRecordToData(
        journeyId: active.id,
        dateKey: dateKey,
        answer: completed ? DayAnswerValue.completed : DayAnswerValue.missed,
        updatedAt: now,
      ),
      SetOptions(merge: true),
    );
  }

  @override
  Stream<List<DayAnswer>> watchDayAnswers(String journeyId) async* {
    final firestore = await _firestore();
    yield* JourneyFirestorePaths.dayRecordsOf(
      firestore,
      uid,
      journeyId,
    ).orderBy(JourneyFirestoreFields.date).snapshots().map((snapshot) {
      final answers = <DayAnswer>[];
      for (final document in snapshot.docs) {
        final answer = journeyDayAnswerFromData(document.id, document.data());
        if (answer != null) answers.add(answer);
      }
      return List<DayAnswer>.unmodifiable(answers);
    });
  }

  /// Whether Firestore still has local writes for the active journey.
  ///
  /// Optional diagnostic only; no UI consumes it yet.
  Stream<bool> watchActiveJourneyHasPendingWrites() async* {
    final firestore = await _firestore();
    yield* JourneyFirestorePaths.activeJourneyQuery(
      firestore,
      uid,
    ).snapshots().map((snapshot) => snapshot.metadata.hasPendingWrites);
  }

  Future<Journey?> _activeJourney(FirebaseFirestore firestore) async {
    final snapshot = await JourneyFirestorePaths.activeJourneyQuery(
      firestore,
      uid,
    ).get();
    return _journeyFromSnapshot(snapshot);
  }

  Journey? _journeyFromSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (snapshot.docs.isEmpty) return null;
    final document = snapshot.docs.first;
    return journeyFromData(document.id, document.data());
  }
}
