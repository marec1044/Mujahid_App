import 'package:firebase_auth/firebase_auth.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/models/user_model.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';
import 'package:mujahid/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this.dataSource});

  final FirebaseAuthDataSource dataSource;

  AppUser _mapToAppUser(User? user) {
    if (user == null) {
      return const AppUser(uid: '');
    }
    return UserModel.fromFirebaseUser(user);
  }

  @override
  Future<AppUser> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await dataSource.registerWithEmail(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      throw const UnknownAuthException(message: 'فشل إنشاء الحساب');
    }

    await user.updateDisplayName(displayName);
    await user.reload();

    final updatedUser = firebaseAuth.currentUser;
    if (updatedUser == null) {
      throw const UnknownAuthException(message: 'فشل تسجيل الدخول بعد الإنشاء');
    }

    return _mapToAppUser(updatedUser);
  }

  @override
  Future<AppUser> loginWithEmail({
    required String email,
    required String password,
  }) async {
    await dataSource.loginWithEmail(email: email, password: password);
    final user = dataSource.currentUser;
    if (user == null) {
      throw const UnknownAuthException(message: 'فشل تسجيل الدخول');
    }
    return _mapToAppUser(user);
  }

  @override
  Future<AppUser> loginWithGoogle() async {
    final credential = await dataSource.loginWithGoogle();

    final user = credential.user;
    if (user == null) {
      throw const UnknownAuthException(
        code: 'google-sign-in-no-user',
        message: 'فشل تسجيل الدخول عبر جوجل',
      );
    }

    return _mapToAppUser(user);
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    await dataSource.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> logout() async {
    await dataSource.logout();
  }

  @override
  Stream<AppUser?> authStateChanges() {
    return dataSource.authStateChanges().map((user) {
      if (user == null) return null;
      return _mapToAppUser(user);
    });
  }

  @override
  AppUser? get currentUser {
    final user = dataSource.currentUser;
    if (user == null) return null;
    return _mapToAppUser(user);
  }

  FirebaseAuth get firebaseAuth => dataSource.firebaseAuth;
}
