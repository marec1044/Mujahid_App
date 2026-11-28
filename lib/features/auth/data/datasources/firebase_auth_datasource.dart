import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';

class FirebaseAuthDataSource {
  FirebaseAuthDataSource({
    required this.firebaseAuth,
    required this.googleSignIn,
  });

  final FirebaseAuth firebaseAuth;
  final GoogleSignIn googleSignIn;

  bool _googleSignInInitialized = false;

  Future<void> _ensureGoogleSignInInitialized() async {
    if (!_googleSignInInitialized) {
      await googleSignIn.initialize();
      _googleSignInInitialized = true;
    }
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    }
  }

  Future<UserCredential> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    }
  }

  Future<UserCredential?> loginWithGoogle() async {
    try {
      await _ensureGoogleSignInInitialized();

      final GoogleSignInAccount googleUser =
          await googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw const UnknownAuthException(message: 'رمز المصادقة غير متوفر');
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      return await firebaseAuth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null; // User cancelled — not an authentication error
      }
      // Debug only: exception codes/descriptions, never tokens or credentials.
      debugPrint('GoogleSignInException (${e.code}): ${e.description}');
      switch (e.code) {
        case GoogleSignInExceptionCode.clientConfigurationError:
          throw const UnknownAuthException(
            message:
                'إعداد تسجيل الدخول عبر جوجل غير مكتمل في Firebase، راجع إعدادات المشروع',
          );
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw const UnknownAuthException(
            message: 'خدمة جوجل غير متاحة على هذا الجهاز، تأكد من Google Play Services',
          );
        case GoogleSignInExceptionCode.uiUnavailable:
        case GoogleSignInExceptionCode.interrupted:
          throw const UnknownAuthException(
            message: 'تعذر عرض نافذة تسجيل الدخول، حاول مرة أخرى',
          );
        default:
          throw const UnknownAuthException(
            message: 'فشل تسجيل الدخول عبر جوجل',
          );
      }
    } on FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    } on Exception {
      // Never swallow unexpected errors silently — surface a message and
      // keep the underlying failure visible while debugging.
      debugPrint('Unexpected Google Sign-In failure');
      throw const UnknownAuthException(
        message: 'فشل تسجيل الدخول عبر جوجل',
      );
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    }
  }

  Future<void> logout() async {
    await googleSignIn.signOut();
    await firebaseAuth.signOut();
    _googleSignInInitialized = false;
  }

  Stream<User?> authStateChanges() {
    return firebaseAuth.authStateChanges();
  }

  User? get currentUser => firebaseAuth.currentUser;
}

AuthException mapFirebaseAuthException(Object error) {
  if (error is! FirebaseAuthException) {
    return UnknownAuthException(message: error.toString());
  }

  final code = error.code;

  switch (code) {
    case 'user-not-found':
      return UserNotFoundException(code: code);
    case 'wrong-password':
    case 'invalid-credential':
      return WrongPasswordException(code: code);
    case 'email-already-in-use':
      return EmailAlreadyInUseException(code: code);
    case 'invalid-email':
      return InvalidEmailException(code: code);
    case 'weak-password':
      return WeakPasswordException(code: code);
    case 'too-many-requests':
      return TooManyRequestsException(code: code);
    case 'network-request-failed':
      return NetworkRequestFailedException(code: code);
    case 'user-disabled':
      return const UnknownAuthException(
        code: 'user-disabled',
        message: 'تم تعطيل هذا الحساب، تواصل مع الدعم',
      );
    case 'operation-not-allowed':
      return const UnknownAuthException(
        code: 'operation-not-allowed',
        message: 'طريقة تسجيل الدخول هذه غير مفعلة في Firebase',
      );
    case 'account-exists-with-different-credential':
      return const UnknownAuthException(
        code: 'account-exists-with-different-credential',
        message: 'هذا الحساب مسجل بطريقة تسجيل دخول أخرى',
      );
    case 'requires-recent-login':
      return const UnknownAuthException(
        code: 'requires-recent-login',
        message: 'يلزم تسجيل الدخول مرة أخرى لإتمام هذه العملية',
      );
    default:
      return UnknownAuthException(
        code: code,
        message: 'حدث خطأ غير معروف',
      );
  }
}
