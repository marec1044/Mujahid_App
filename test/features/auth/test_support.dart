import 'dart:async';

import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/auth/domain/repositories/auth_repository.dart';

/// Minimal [AuthRepository] for widget tests.
///
/// Only the read paths used by the account widgets are implemented; every
/// mutating path throws so a test cannot accidentally sign in or out.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.currentUser, Stream<AppUser?>? changes})
    : _changes = changes;

  @override
  AppUser? currentUser;

  final Stream<AppUser?>? _changes;

  @override
  Stream<AppUser?> authStateChanges() =>
      _changes ?? const Stream<AppUser?>.empty();

  Never _unsupported() => throw UnimplementedError('Not used in this test');

  @override
  Future<AppUser> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) => _unsupported();

  @override
  Future<AppUser> loginWithEmail({
    required String email,
    required String password,
  }) => _unsupported();

  @override
  Future<AppUser?> loginWithGoogle() => _unsupported();

  @override
  Future<void> sendPasswordResetEmail({required String email}) =>
      _unsupported();

  @override
  Future<void> logout() => _unsupported();
}
