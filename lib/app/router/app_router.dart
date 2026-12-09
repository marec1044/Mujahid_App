import 'package:go_router/go_router.dart';

import '../../features/ai_assistant/presentation/pages/assistant_chat_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/challenge/presentation/pages/music_challenge_page.dart';
import '../../features/fajr_companions/presentation/pages/fajr_companions_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/splash/presentation/pages/splash_page.dart';
import '../../shared/widgets/feature_page_shell.dart';
import '../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import 'app_routes.dart';

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      name: 'splash',
      builder: (context, state) =>
          SplashPage(returnTo: state.uri.queryParameters['returnTo']),
    ),
    GoRoute(
      path: AppRoutes.root,
      name: 'root',
      builder: (context, state) => const HomePage(),
    ),
    GoRoute(
      path: AppRoutes.home,
      name: 'home',
      builder: (context, state) => const HomePage(),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      name: 'onboarding',
      builder: (context, state) => const OnboardingPage(),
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
        builder: (context, state) => route.destination == MujahidDestination.ai
            ? const AssistantChatPage()
            : route.name == 'challenge'
            ? MusicChallengePage(action: state.uri.queryParameters['action'])
            : route.name == 'fajr-companions'
            ? FajrCompanionsPage(
                openSessionId: state.uri.queryParameters['sessionId'],
                openSessionExpiresAt: int.tryParse(
                  state.uri.queryParameters['expiresAt'] ?? '',
                ),
              )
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
        destination: null,
      ),
    ];
