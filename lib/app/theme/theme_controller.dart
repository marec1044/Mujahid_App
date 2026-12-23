import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppThemeController {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.light);
  static const _key = 'app_theme_mode';

  static Future<void> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      mode.value = preferences.getString(_key) == 'dark'
          ? ThemeMode.dark
          : ThemeMode.light;
    } catch (error) {
      debugPrint('Could not load theme preference: $error');
    }
  }

  static void toggleFrom(Brightness brightness) {
    mode.value = brightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    final selectedMode = mode.value;
    SharedPreferences.getInstance()
        .then(
          (preferences) => preferences.setString(
            _key,
            selectedMode == ThemeMode.dark ? 'dark' : 'light',
          ),
        )
        .catchError((Object error) {
          debugPrint('Could not save theme preference: $error');
          return false;
        });
  }
}
