import 'package:firebase_auth/firebase_auth.dart';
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
      throw const UnknownAuthException(
        message: 'فشل تسجيل الدخول عبر جوجل',
      );
    } on FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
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
    default:
      return UnknownAuthException(
        code: code,
        message: 'حدث خطأ غير معروف',
      );
  }
}
