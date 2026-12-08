import 'package:mujahid/features/auth/domain/entities/app_user.dart';

abstract interface class AuthRepository {
  Future<AppUser> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  });

  Future<AppUser> loginWithEmail({
    required String email,
    required String password,
  });

  Future<AppUser?> loginWithGoogle();

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> logout();

  Stream<AppUser?> authStateChanges();

  AppUser? get currentUser;
}
