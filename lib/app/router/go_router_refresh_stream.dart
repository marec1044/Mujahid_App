import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../app_bootstrap.dart';

/// A [ChangeNotifier] that re-notifies whenever Firebase Auth state changes,
/// so GoRouter can re-evaluate its `redirect` callback on every auth event.
///
/// Firebase is initialized asynchronously after the app starts (the splash
/// screen waits for [AppBootstrap.ready]), so this class must not touch
/// `FirebaseAuth.instance` in its constructor.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream() {
    _attach();
  }

  StreamSubscription<User?>? _subscription;
  bool _disposed = false;

  Future<void> _attach() async {
    try {
      await AppBootstrap.ready;
      if (_disposed || Firebase.apps.isEmpty) return;

      _subscription = FirebaseAuth.instance.authStateChanges().listen((_) {
        if (!_disposed) notifyListeners();
      });

      // Re-evaluate the current route once auth is available.
      if (!_disposed) notifyListeners();
    } catch (_) {
      // Firebase is unavailable (for example in a widget test). The app can
      // still render; auth-dependent routes will be handled once it is ready.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
