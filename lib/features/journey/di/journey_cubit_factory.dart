import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../auth/data/datasources/firebase_auth_datasource.dart';
import '../../auth/data/repositories/auth_repository_impl.dart';
import '../data/repositories/fake_journey_repository.dart';
import '../data/repositories/firestore_journey_repository.dart';
import '../data/repositories/journey_debug_preview.dart';
import '../domain/repositories/journey_repository.dart';
import '../domain/services/journey_derived.dart';
import '../presentation/state/journey_cubit.dart';

/// Feature composition point for Journey.
///
/// One repository is shared by every page of the same signed-in uid so battle
/// selection, home and history see the same data. The real app uses Firestore;
/// debug previews and pre-Firebase contexts keep the in-memory fake.
abstract final class JourneyCubitFactory {
  static final Map<String, JourneyRepository> _repositories = {};
  static String? _repositoryUid;
  static AuthRepositoryImpl? _authRepository;

  /// The repository shared by all Journey pages for [uid].
  static JourneyRepository repositoryFor(String uid, {JourneyClock? clock}) {
    if (_repositoryUid != uid) {
      _disposeRepositories();
      _repositoryUid = uid;
    }
    return _repositories.putIfAbsent(
      uid,
      () => _createRepository(uid, clock: clock),
    );
  }

  /// Picks the implementation for [uid] without touching Firestore eagerly.
  ///
  /// The preview check runs first, so a preview can never read or write real
  /// Firestore data. `Firebase.apps.isEmpty` covers unit tests and any context
  /// where Firebase has not been initialized; such callers keep the fake.
  static JourneyRepository _createRepository(
    String uid, {
    JourneyClock? clock,
  }) {
    if (debugJourneyPreviewStartOffset() != null) {
      return createDebugJourneyRepository(clock: clock);
    }
    if (Firebase.apps.isEmpty) {
      return createDebugJourneyRepository(clock: clock);
    }
    return FirestoreJourneyRepository(uid: uid, clock: clock);
  }

  static JourneyCubit create({
    required String uid,
    JourneyRepository? repository,
    JourneyClock? clock,
  }) {
    return JourneyCubit(
      repository: repository ?? repositoryFor(uid, clock: clock),
      clock: clock,
    );
  }

  /// The signed-in uid, or null before Firebase/auth is ready.
  static String? resolveUid() {
    try {
      if (Firebase.apps.isEmpty) return null;
      return _auth().currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Auth changes mapped to uid changes. Tests with an explicit uid never
  /// subscribe to this because they do not need Firebase.
  static Stream<String?> watchUid() {
    try {
      if (Firebase.apps.isEmpty) return Stream<String?>.value(null);
      return _auth().authStateChanges().map((user) => user?.uid);
    } catch (_) {
      return Stream<String?>.value(null);
    }
  }

  /// Drops every cached fake repository. Used by tests and on uid switches.
  static void reset() {
    _disposeRepositories();
    _repositories.clear();
    _repositoryUid = null;
  }

  static AuthRepositoryImpl _auth() {
    return _authRepository ??= AuthRepositoryImpl(
      dataSource: FirebaseAuthDataSource(
        firebaseAuth: FirebaseAuth.instance,
        googleSignIn: GoogleSignIn.instance,
      ),
    );
  }

  static void _disposeRepositories() {
    for (final repository in _repositories.values) {
      // The fake owns broadcast controllers; the Firestore repository holds no
      // client-side resources, so dropping it is enough.
      if (repository is FakeJourneyRepository) repository.dispose();
    }
    _repositories.clear();
  }
}
