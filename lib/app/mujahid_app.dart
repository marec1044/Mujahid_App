import 'package:flutter/material.dart';

import 'router/app_router.dart';
import 'theme/dark_theme.dart';
import 'theme/light_theme.dart';
import 'theme/theme_controller.dart';

class MujahidApp extends StatelessWidget {
  const MujahidApp({super.key});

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
