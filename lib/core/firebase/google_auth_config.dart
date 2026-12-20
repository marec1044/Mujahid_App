import 'package:flutter/foundation.dart';

/// Configuration for Google Sign-In authentication.
abstract final class GoogleAuthConfig {
  /// Web OAuth client ID (`client_type: 3`) from
  /// `android/app/google-services.json`. Android's Credential Manager requires
  /// this as the `serverClientId` to issue an ID token for Firebase Auth.
  ///
  /// Override with `--dart-define=GOOGLE_SERVER_CLIENT_ID=...` when pointing at
  /// another Firebase project.
  static const String defaultServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '9741459483-or358tk7kpqjoikkml02fo5ppbq87d75.apps.googleusercontent.com',
  );

  /// Only Android consumes [defaultServerClientId] in this app's setup; web
  /// forbids `serverClientId` and iOS configuration is not present yet.
  static bool get usesServerClientId =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
}
