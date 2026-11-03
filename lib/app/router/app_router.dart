import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/features/auth/presentation/pages/reset_password_page.dart';

import '../../features/home/presentation/pages/home_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import 'app_routes.dart';

final appRouter = GoRouter(
  initialLocation: AppRoutes.home,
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
    for (final route in _featureRoutes)
      GoRoute(
        path: route.path,
        name: route.name,
        builder: (context, state) => const Scaffold(),
      ),
  ],
);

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
