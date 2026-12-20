import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/core/firebase/google_auth_config.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';

class FirebaseAuthDataSource {
  FirebaseAuthDataSource({
    required this.firebaseAuth,
    required this.googleSignIn,
    String? serverClientId,
  }) : serverClientId =
           serverClientId ?? GoogleAuthConfig.defaultServerClientId;

  final FirebaseAuth firebaseAuth;
  final GoogleSignIn googleSignIn;

  /// Android's Credential Manager server client ID (the web OAuth client).
  final String? serverClientId;

  /// `GoogleSignIn.initialize` must run once per instance, but every page and
  /// DI factory creates its own [FirebaseAuthDataSource] around the shared
  /// [GoogleSignIn.instance]. Cache the in-flight/completed initialization by
  /// instance so it is never called twice, even across logout/login cycles.
  static final Map<GoogleSignIn, Future<void>> _googleSignInInitializations =
      Map<GoogleSignIn, Future<void>>.identity();

  Future<void> _ensureGoogleSignInInitialized() {
    return _googleSignInInitializations.putIfAbsent(
      googleSignIn,
      _initializeGoogleSignInOnce,
    );
  }

  Future<void> _initializeGoogleSignInOnce() async {
    try {
      await _initializeGoogleSignIn();
    } catch (_) {
      // A failed initialization must not poison future retry attempts.
      _googleSignInInitializations.remove(googleSignIn);
      rethrow;
    }
  }

  Future<void> _initializeGoogleSignIn() async {
    final configuredServerClientId = serverClientId;
    final androidServerClientId =
        GoogleAuthConfig.usesServerClientId &&
            configuredServerClientId != null &&
            configuredServerClientId.isNotEmpty
        ? configuredServerClientId
        : null;
    try {
      await googleSignIn.initialize(serverClientId: androidServerClientId);
    } on GoogleSignInException catch (e) {
      debugPrint(
        'GoogleSignIn initialize failed (${e.code}): ${e.description}',
      );
      throw _mapGoogleSignInException(e);
    } catch (error, stackTrace) {
      debugPrint(
        'Unexpected GoogleSignIn initialize failure: $error\n$stackTrace',
      );
      throw const UnknownAuthException(
        code: 'google-sign-in-initialization-failed',
        message: 'تعذر تهيئة تسجيل الدخول عبر جوجل، حاول مرة أخرى',
      );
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

  Future<UserCredential> loginWithGoogle() async {
    await _ensureGoogleSignInInitialized();

    final GoogleSignInAccount googleUser;
    try {
      googleUser = await googleSignIn.authenticate();
    } on GoogleSignInException catch (e) {
      // Never treat every failure as a silent cancellation: Android's
      // Credential Manager reports some configuration errors as "canceled"
      // after the account chooser closes, so surface it to the caller.
      debugPrint(
        'GoogleSignIn authenticate failed (${e.code}): ${e.description}',
      );
      throw _mapGoogleSignInException(e);
    } catch (error, stackTrace) {
      debugPrint(
        'Unexpected Google Sign-In authenticate failure: '
        '$error\n$stackTrace',
      );
      throw const UnknownAuthException(
        code: 'google-sign-in-failed',
        message: 'فشل تسجيل الدخول عبر جوجل',
      );
    }

    final String? idToken = googleUser.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const UnknownAuthException(
        code: 'google-id-token-missing',
        message: 'تعذر الحصول على رمز التحقق من حساب جوجل، حاول مرة أخرى',
      );
    }

    final OAuthCredential credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    try {
      return await firebaseAuth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Google sign-in failed (${e.code}): ${e.message}');
      throw mapFirebaseAuthException(e);
    } catch (error, stackTrace) {
      debugPrint(
        'Unexpected Firebase Google sign-in failure: $error\n$stackTrace',
      );
      throw const UnknownAuthException(
        code: 'google-sign-in-failed',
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
    try {
      // Sign-out uses the same already-initialized GoogleSignIn singleton;
      // never reset initialization after logging out.
      await _ensureGoogleSignInInitialized();
      await googleSignIn.signOut();
    } catch (error) {
      // Always clear the Firebase session even if Google sign-out fails.
      debugPrint('Google sign-out failed: $error');
    } finally {
      await firebaseAuth.signOut();
    }
  }

  Stream<User?> authStateChanges() {
    return firebaseAuth.authStateChanges();
  }

  User? get currentUser => firebaseAuth.currentUser;
}

AuthException _mapGoogleSignInException(GoogleSignInException e) {
  switch (e.code) {
    case GoogleSignInExceptionCode.canceled:
      return const UserCancelledException(
        code: 'google-sign-in-canceled',
        message:
            'لم يكتمل تسجيل الدخول عبر جوجل. إن اخترت حسابًا ولم يتم الدخول فتحقق من إعدادات خدمة Google Sign-In.',
      );
    case GoogleSignInExceptionCode.clientConfigurationError:
      return const UnknownAuthException(
        code: 'google-sign-in-client-configuration',
        message:
            'إعداد تسجيل الدخول عبر جوجل غير مكتمل في Firebase، راجع إعدادات المشروع',
      );
    case GoogleSignInExceptionCode.providerConfigurationError:
      return const UnknownAuthException(
        code: 'google-sign-in-provider-configuration',
        message:
            'خدمة جوجل غير متاحة على هذا الجهاز، تأكد من Google Play Services',
      );
    case GoogleSignInExceptionCode.uiUnavailable:
    case GoogleSignInExceptionCode.interrupted:
      return const UnknownAuthException(
        code: 'google-sign-in-ui-unavailable',
        message: 'تعذر عرض نافذة تسجيل الدخول، حاول مرة أخرى',
      );
    case GoogleSignInExceptionCode.userMismatch:
      return const UnknownAuthException(
        code: 'google-sign-in-user-mismatch',
        message: 'الحساب المختار لا يطابق الجلسة الحالية، حاول مرة أخرى',
      );
    case GoogleSignInExceptionCode.unknownError:
      return const UnknownAuthException(
        code: 'google-sign-in-unknown',
        message: 'فشل تسجيل الدخول عبر جوجل',
      );
  }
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
      return UnknownAuthException(code: code, message: 'حدث خطأ غير معروف');
  }
}
