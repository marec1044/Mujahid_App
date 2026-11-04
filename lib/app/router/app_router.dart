import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mujahid/features/auth/presentation/pages/reset_password_page.dart';
import 'package:mujahid/features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import 'app_routes.dart';

/// Single repository instance used by the router to observe auth state.
final _authRepository = AuthRepositoryImpl(
  dataSource: FirebaseAuthDataSource(
    firebaseAuth: FirebaseAuth.instance,
    googleSignIn: GoogleSignIn.instance,
  ),
);

final appRouter = GoRouter(
  initialLocation: AppRoutes.onboarding,
  refreshListenable: GoRouterRefreshStream(_authRepository.authStateChanges()),
  redirect: (context, state) async {
    // Firebase auth state is the only source of truth for session status;
    // SharedPreferences is used solely for the onboarding flag.
    final prefs = await SharedPreferences.getInstance();
    final completed = prefs.getBool('onboarding_completed') ?? false;

    // The first emission restores the persisted Firebase session, so this is
    // the authoritative auth state at startup (avoids flashing Login).
    final user = await _authRepository.authStateChanges().first;
    final isAuthenticated = user != null;

    final location = state.matchedLocation;
    final isOnboarding = location == AppRoutes.onboarding;
    final isAuthRoute = [
      AppRoutes.login,
      AppRoutes.register,
      AppRoutes.resetPassword,
    ].contains(location);

    // 1) Onboarding first — behaviour unchanged for new users.
    if (!completed && !isOnboarding && !isAuthRoute) {
      return AppRoutes.onboarding;
    }
    if (completed && isOnboarding) {
      return isAuthenticated ? AppRoutes.home : AppRoutes.login;
    }
    if (isOnboarding) {
      return null;
    }

    // 2) Auth-state guard: Home requires a user, Login requires no user.
    if (!isAuthenticated && !isAuthRoute) {
      return AppRoutes.login;
    }
    if (isAuthenticated &&
        (location == AppRoutes.login ||
            location == AppRoutes.register ||
            location == AppRoutes.onboarding)) {
      return AppRoutes.home;
    }
    return null;
  },
  routes: [
    GoRoute(
      path: AppRoutes.home,
      name: 'home',
      builder: (context, state) => const HomePage(),
    ),
    GoRoute(
      path: AppRoutes.login,
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: AppRoutes.register,
      name: 'register',
      builder: (context, state) => const RegisterPage(),
    ),
    GoRoute(
      path: AppRoutes.resetPassword,
      name: 'reset-password',
      builder: (context, state) => const ResetPasswordPage(),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      name: 'onboarding',
      builder: (context, state) => const OnboardingPage(),
    ),
    for (final route in _featureRoutes)
      GoRoute(
        path: route.path,
        name: route.name,
        builder: (context, state) => const Scaffold(),
      ),
  ],
);

/// Re-emits router redirects whenever [stream] produces an event.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

const _featureRoutes = <({String name, String path})>[
  (name: 'prayer', path: AppRoutes.prayer),
  (name: 'quran', path: AppRoutes.quran),
  (name: 'adhkar', path: AppRoutes.adhkar),
  (name: 'journey', path: AppRoutes.journey),
  (name: 'challenge', path: AppRoutes.challenge),
  (name: 'privacy', path: AppRoutes.privacy),
  (name: 'smart-detection', path: AppRoutes.smartDetection),
  (name: 'intelligent-reminders', path: AppRoutes.intelligentReminders),
  (name: 'ai-assistant', path: AppRoutes.aiAssistant),
  (name: 'good-deeds', path: AppRoutes.goodDeeds),
  (name: 'fajr-companions', path: AppRoutes.fajrCompanions),
];
