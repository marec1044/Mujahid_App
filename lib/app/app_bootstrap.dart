import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

abstract final class AppBootstrap {
  static Future<void> ready = Future<void>.value();

  /// Connects to the local Firebase emulators when the debug-only dart-define
  /// flags allow it. Release builds and default configurations always skip this,
  /// so production always talks to the real Firebase project.
  static Future<void> connectToEmulatorsIfEnabled() async {
    if (!kDebugMode) return;
    if (!bool.fromEnvironment('USE_FIRESTORE_EMULATOR', defaultValue: false)) {
      return;
    }
    final host = String.fromEnvironment(
      'FIRESTORE_EMULATOR_HOST',
      defaultValue: '10.0.2.2',
    );
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseAuth.instance.useAuthEmulator(host, 9099);
  }
}
