import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../features/quran/presentation/pages/quran_page.dart';
import '../../shared/widgets/feature_page_shell.dart';
import '../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import 'app_routes.dart';

final appRouter = GoRouter(
  initialLocation: AppRoutes.quran,
  routes: [
    GoRoute(path: '/', redirect: (context, state) => AppRoutes.quran),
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
        builder: (context, state) => route.name == 'quran'
            ? const QuranPage()
            : FeaturePageShell(currentDestination: route.destination),
      ),
  ],
);

const _featureRoutes =
    <({String name, String path, MujahidDestination? destination})>[
      (
        name: 'settings',
        path: AppRoutes.settings,
        destination: MujahidDestination.settings,
      ),
      (name: 'prayer', path: AppRoutes.prayer, destination: null),
      (
        name: 'quran',
        path: AppRoutes.quran,
        destination: MujahidDestination.quran,
      ),
      (name: 'adhkar', path: AppRoutes.adhkar, destination: null),
      (name: 'journey', path: AppRoutes.journey, destination: null),
      (name: 'challenge', path: AppRoutes.challenge, destination: null),
      (name: 'privacy', path: AppRoutes.privacy, destination: null),
      (
        name: 'smart-detection',
        path: AppRoutes.smartDetection,
        destination: null,
      ),
      (
        name: 'intelligent-reminders',
        path: AppRoutes.intelligentReminders,
        destination: null,
      ),
      (
        name: 'ai-assistant',
        path: AppRoutes.aiAssistant,
        destination: MujahidDestination.ai,
      ),
      (name: 'good-deeds', path: AppRoutes.goodDeeds, destination: null),
      (
        name: 'fajr-companions',
        path: AppRoutes.fajrCompanions,
        destination: MujahidDestination.prayerCompanions,
      ),
    ];
