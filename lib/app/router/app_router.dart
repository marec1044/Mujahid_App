import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_categories_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_completion_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_dhikr_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_session_page.dart';
import '../../features/good_deeds/presentation/pages/good_deeds_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../shared/widgets/feature_page_shell.dart';
import '../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import 'app_routes.dart';

final appRouter = GoRouter(initialLocation: AppRoutes.home, routes: appRoutes);

/// Exposed so route resolution can be tested without booting the whole app.
final appRoutes = <RouteBase>[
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
    path: AppRoutes.adhkar,
    name: 'adhkar',
    builder: (context, state) => const AdhkarCategoriesPage(),
  ),
  GoRoute(
    path: AppRoutes.adhkarSessionPattern,
    name: 'adhkar-session',
    builder: (context, state) =>
        AdhkarSessionPage(categoryId: state.pathParameters['categoryId']!),
  ),
  GoRoute(
    path: AppRoutes.adhkarDhikrPattern,
    name: 'adhkar-dhikr',
    builder: (context, state) => AdhkarDhikrPage(
      categoryId: state.pathParameters['categoryId']!,
      index: int.tryParse(state.pathParameters['index'] ?? '') ?? 0,
    ),
  ),
  GoRoute(
    path: AppRoutes.adhkarCompletePattern,
    name: 'adhkar-complete',
    builder: (context, state) =>
        AdhkarCompletionPage(categoryId: state.pathParameters['categoryId']!),
  ),
  GoRoute(
    path: AppRoutes.goodDeeds,
    name: 'good-deeds',
    builder: (context, state) => const GoodDeedsPage(),
  ),
  for (final route in _featureRoutes)
    GoRoute(
      path: route.path,
      name: route.name,
      builder: (context, state) =>
          FeaturePageShell(currentDestination: route.destination),
    ),
];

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
      (
        name: 'fajr-companions',
        path: AppRoutes.fajrCompanions,
        destination: MujahidDestination.prayerCompanions,
      ),
    ];
