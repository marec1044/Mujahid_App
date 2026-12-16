import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/adhkar/presentation/state/adhkar_completion_store.dart';
import '../features/challenge/data/music_detection_platform.dart';
import 'router/app_routes.dart';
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MusicDetectionPlatform.setActionHandler(_handleMusicAction);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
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
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Reset check marks whose 24-hour window elapsed while the app was away.
      AdhkarCompletionStore.instance.purgeExpired();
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
      routerConfig: appRouter,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  );
}
