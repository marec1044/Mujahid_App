import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// A [ChangeNotifier] that re-notifies whenever Firebase Auth state changes,
/// so GoRouter can re-evaluate its `redirect` callback on every auth event.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream() {
    _subscription = FirebaseAuth.instance.authStateChanges().listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<User?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
