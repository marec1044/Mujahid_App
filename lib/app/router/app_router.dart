import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../features/adhkar/presentation/pages/adhkar_categories_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_completion_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_dhikr_page.dart';
import '../../features/adhkar/presentation/pages/adhkar_session_page.dart';
import '../../features/hadith/presentation/pages/hadith_collection_page.dart';
import '../../features/hadith/presentation/pages/hadith_detail_page.dart';
import '../../features/ai_assistant/presentation/pages/assistant_chat_page.dart';
import '../../features/auth/data/datasources/firebase_auth_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../features/challenge/presentation/pages/challenge_complete_page.dart';
import '../../features/challenge/presentation/pages/challenge_daily_page.dart';
import '../../features/challenge/presentation/pages/challenge_intro_page.dart';
import '../../features/challenge/presentation/pages/music_challenge_page.dart';
import '../../features/fajr_companions/presentation/pages/fajr_companions_page.dart';
import '../../features/good_deeds/presentation/pages/good_deeds_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/intelligent_reminders/presentation/pages/intelligent_reminders_info_page.dart';
import '../../features/prayer/presentation/pages/prayer_adherence_page.dart';
import '../../features/prayer/presentation/pages/prayer_page.dart';
import '../../features/prayer/presentation/pages/qibla_page.dart';
import '../../features/journey/domain/entities/battle_type.dart';
import '../../features/journey/presentation/pages/battle_selection_page.dart';
import '../../features/journey/presentation/pages/journey_empty_state_page.dart';
import '../../features/journey/presentation/pages/journey_home_page.dart';
import '../../features/journey/presentation/pages/journey_progress_history_page.dart';
import '../../features/quran/presentation/pages/quran_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/splash/presentation/pages/splash_page.dart';
import '../../shared/widgets/feature_page_shell.dart';
import '../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import 'app_routes.dart';
import 'go_router_refresh_stream.dart';

final _authRepository = AuthRepositoryImpl(
  dataSource: FirebaseAuthDataSource(
    firebaseAuth: FirebaseAuth.instance,
    googleSignIn: GoogleSignIn.instance,
  ),
);

final _goRouterRefreshStream = GoRouterRefreshStream();

/// Exposed so route resolution can be tested without booting the whole app.
final appRoutes = <RouteBase>[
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
  GoRoute(
    path: AppRoutes.journey,
    name: 'journey',
    builder: (context, state) => const JourneyEmptyStatePage(),
  ),
  GoRoute(
    path: AppRoutes.battleSelection,
    name: 'battle-selection',
    builder: (context, state) => const BattleSelectionPage(),
  ),
  GoRoute(
    path: AppRoutes.journeyHome,
    name: 'journey-home',
    builder: (context, state) => JourneyHomePage(
      battleType: state.extra is BattleType ? state.extra as BattleType : null,
    ),
  ),
  GoRoute(
    path: AppRoutes.journeyProgressHistory,
    name: 'journey-progress-history',
    builder: (context, state) => const JourneyProgressHistoryPage(),
  ),
  GoRoute(
    path: AppRoutes.challenge,
    name: 'challenge',
    builder: (context, state) => const ChallengeIntroPage(),
  ),
  GoRoute(
    path: AppRoutes.musicChallenge,
    name: 'music-challenge',
    builder: (context, state) =>
        MusicChallengePage(action: state.uri.queryParameters['action']),
  ),
  GoRoute(
    path: AppRoutes.challengeDaily,
    name: 'challenge-daily',
    builder: (context, state) => const ChallengeDailyPage(),
  ),
  GoRoute(
    path: AppRoutes.challengeComplete,
    name: 'challenge-complete',
    builder: (context, state) => const ChallengeCompletePage(),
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
    path: AppRoutes.hadith,
    name: 'hadith',
    builder: (context, state) => const HadithCollectionPage(),
  ),
  GoRoute(
    path: AppRoutes.hadithDetail,
    name: 'hadith-detail',
    builder: (context, state) =>
        HadithDetailPage(hadithId: state.pathParameters['hadithId']!),
  ),
  GoRoute(
    path: AppRoutes.goodDeeds,
    name: 'good-deeds',
    builder: (context, state) => const GoodDeedsPage(),
  ),
  GoRoute(
    path: AppRoutes.intelligentRemindersInfo,
    name: 'intelligent-reminders-info',
    builder: (context, state) => const IntelligentRemindersInfoPage(),
  ),
  GoRoute(
    path: AppRoutes.qibla,
    name: 'qibla',
    builder: (context, state) => const QiblaPage(),
  ),
  GoRoute(
    path: AppRoutes.prayerAdherence,
    name: 'prayer-adherence',
    builder: (context, state) => const PrayerAdherencePage(),
  ),
  for (final route in _featureRoutes)
    GoRoute(
      path: route.path,
      name: route.name,
      builder: (context, state) => route.name == 'prayer'
          ? const PrayerPage()
          : switch (route.destination) {
              MujahidDestination.ai => const AssistantChatPage(),
              MujahidDestination.settings => const SettingsPage(),
              // QuranPage owns its reader controls and bottom navigation.
              // Wrapping it in FeaturePageShell would render a second nav bar.
              MujahidDestination.quran => const QuranPage(),
              MujahidDestination.prayer => FajrCompanionsPage(
                openSessionId: state.uri.queryParameters['sessionId'],
                openSessionExpiresAt: int.tryParse(
                  state.uri.queryParameters['expiresAt'] ?? '',
                ),
              ),
              _ => FeaturePageShell(currentDestination: route.destination),
            },
    ),
];

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  refreshListenable: _goRouterRefreshStream,
  redirect: (context, state) {
    final isSplash = state.matchedLocation == AppRoutes.splash;
    final isAuthRoute =
        state.matchedLocation == AppRoutes.login ||
        state.matchedLocation == AppRoutes.register ||
        state.matchedLocation == AppRoutes.resetPassword ||
        state.matchedLocation == AppRoutes.onboarding;

    // The splash screen owns its own timing and then navigates to the
    // requested destination. Redirecting it early would skip the intro.
    if (isSplash) return null;

    // Firebase is initialized asynchronously after the app starts. Until it is
    // ready, leave routing alone rather than touching FirebaseAuth.
    if (Firebase.apps.isEmpty) return null;

    final isAuthenticated = _authRepository.currentUser != null;
    if (!isAuthenticated && !isAuthRoute) return AppRoutes.login;
    if (isAuthenticated && isAuthRoute) return AppRoutes.home;
    return null;
  },
  routes: appRoutes,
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
        destination: MujahidDestination.prayer,
      ),
    ];
