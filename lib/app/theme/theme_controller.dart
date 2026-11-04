import 'package:flutter/material.dart';

abstract final class AppThemeController {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);

  static void toggleFrom(Brightness brightness) {
    mode.value = brightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
  }
}
