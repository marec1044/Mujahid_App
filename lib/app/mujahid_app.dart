import 'package:flutter/material.dart';

import 'router/app_router.dart';
import 'theme/dark_theme.dart';
import 'theme/light_theme.dart';

class MujahidApp extends StatelessWidget {
  const MujahidApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'مُجاهد',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar', 'EG'),
    theme: LightTheme.data,
    darkTheme: DarkTheme.data,
    themeMode: ThemeMode.system,
    routerConfig: appRouter,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
