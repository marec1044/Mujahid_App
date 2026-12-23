import 'dart:async';

import 'package:flutter/material.dart';
import '../core/notifications/adhkar_notification_scheduler.dart';
import '../features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'package:flutter/services.dart';

import '../features/adhkar/presentation/state/adhkar_completion_store.dart';
import '../features/challenge/data/music_detection_platform.dart';
import 'router/app_routes.dart';
import 'router/app_back_dispatcher.dart';
import 'router/app_router.dart';
import 'theme/dark_theme.dart';
import 'theme/light_theme.dart';
import 'theme/theme_controller.dart';

class MujahidApp extends StatefulWidget {
  const MujahidApp({super.key});

  @override
  State<MujahidApp> createState() => _MujahidAppState();
}

class _MujahidAppState extends State<MujahidApp> with WidgetsBindingObserver {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final _backDispatcher = AppBackDispatcher(
    router: appRouter,
    messengerKey: _messengerKey,
  );

  static const _adhkarChannel = MethodChannel(
    'com.example.mujahid/adhkar_reminders',
  );

  void _openAdhkarRoute(String route) {
    if (route == AppRoutes.adhkar ||
        route == '/adhkar/morning' ||
        route == '/adhkar/evening') {
      appRouter.go(route);
    }
  }

  Future<void> _connectAdhkarRoutes() async {
    _adhkarChannel.setMethodCallHandler((call) async {
      if (call.method == 'openNotificationRoute' && call.arguments is String) {
        _openAdhkarRoute(call.arguments as String);
      }
    });
    try {
      final route = await _adhkarChannel.invokeMethod<String>(
        'getNotificationRoute',
      );
      if (route != null && mounted) {
        appRouter.go(
          '${AppRoutes.splash}?returnTo=${Uri.encodeComponent(route)}',
        );
      }
    } on MissingPluginException {
      // The durable reminder engine is Android-only.
    } on PlatformException catch (error) {
      debugPrint('Adhkar notification route unavailable: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MusicDetectionPlatform.setActionHandler(_handleMusicAction);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _connectAdhkarRoutes();
      try {
        final action = await MusicDetectionPlatform.consumePendingAction();
        if (action != null) _handleMusicAction(action);
      } on MissingPluginException {
        // Music detection is Android-only.
      } on PlatformException {
        // Keep the app available if Android settings fail.
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _adhkarChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Reset check marks whose 24-hour window elapsed while the app was away.
      AdhkarCompletionStore.instance.purgeExpired();
      final schedule = AdhkarScheduleStore.instance;
      if (schedule.isLoaded) {
        unawaited(
          AdhkarNotificationScheduler.instance
              .apply(schedule)
              .catchError(
                (Object error) =>
                    debugPrint('Adhkar reminder refresh failed: $error'),
              ),
        );
      }
    }
  }

  Future<void> _handleMusicAction(String action) async {
    final query = action == 'play_quran' ? '?action=play_quran' : '';
    appRouter.go('${AppRoutes.musicChallenge}$query');
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: AppThemeController.mode,
    builder: (context, _) => MaterialApp.router(
      title: 'مُجاهد',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      theme: LightTheme.data,
      darkTheme: DarkTheme.data,
      themeMode: AppThemeController.mode.value,
      scaffoldMessengerKey: _messengerKey,
      routeInformationProvider: appRouter.routeInformationProvider,
      routeInformationParser: appRouter.routeInformationParser,
      routerDelegate: appRouter.routerDelegate,
      backButtonDispatcher: _backDispatcher,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}
