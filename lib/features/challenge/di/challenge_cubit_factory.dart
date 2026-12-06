import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../auth/data/datasources/firebase_auth_datasource.dart';
import '../../auth/data/repositories/auth_repository_impl.dart';
import '../data/repositories/challenge_debug_preview.dart';
import '../data/repositories/fake_challenge_repository.dart';
import '../domain/repositories/challenge_repository.dart';
import '../domain/services/challenge_derived.dart';
import '../presentation/state/challenge_cubit.dart';

/// Feature composition point for Challenge.
///
/// The in-memory fake is shared by every page of the same signed-in uid so the
/// intro, daily and completion screens see the same data. Firestore can
/// replace the fake here later without changing the pages.
abstract final class ChallengeCubitFactory {
  static final Map<String, FakeChallengeRepository> _repositories = {};
  static String? _repositoryUid;
  static AuthRepositoryImpl? _authRepository;

  /// The repository shared by all Challenge pages for [uid].
  static ChallengeRepository repositoryFor(
    String uid, {
    ChallengeClock? clock,
  }) {
    if (_repositoryUid != uid) {
      _disposeRepositories();
      _repositoryUid = uid;
    }
    return _repositories.putIfAbsent(
      uid,
      () => createDebugChallengeRepository(clock: clock),
    );
  }

  static ChallengeCubit create({
    required String uid,
    ChallengeRepository? repository,
    ChallengeClock? clock,
  }) {
    return ChallengeCubit(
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
      repository.dispose();
    }
    _repositories.clear();
  }
}
