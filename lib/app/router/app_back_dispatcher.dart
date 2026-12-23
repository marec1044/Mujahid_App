import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'app_routes.dart';

/// Lets routes and dialogs handle back first, then handles a root route.
class AppBackDispatcher extends RootBackButtonDispatcher {
  AppBackDispatcher({
    required this.router,
    required this.messengerKey,
    this.exitApp = SystemNavigator.pop,
  });

  final GoRouter router;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final Future<void> Function() exitApp;
  DateTime? _lastExitPress;

  @override
  Future<bool> didPopRoute() async {
    if (await super.didPopRoute()) {
      _lastExitPress = null;
      return true;
    }

    final path = router.routeInformationProvider.value.uri.path;
    if (path == AppRoutes.register ||
        path == AppRoutes.resetPassword ||
        path == AppRoutes.onboarding) {
      router.go(AppRoutes.login);
      return true;
    }
    if (path != AppRoutes.home &&
        path != AppRoutes.root &&
        path != AppRoutes.login &&
        path != AppRoutes.splash) {
      _lastExitPress = null;
      router.go(AppRoutes.home);
      return true;
    }

    final now = DateTime.now();
    if (_lastExitPress != null &&
        now.difference(_lastExitPress!) < const Duration(seconds: 2)) {
      await exitApp();
    } else {
      _lastExitPress = now;
      messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('اضغط رجوع مرة أخرى للخروج'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
    }
    return true;
  }
}
