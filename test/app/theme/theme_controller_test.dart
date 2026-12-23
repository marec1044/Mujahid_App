import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/app/theme/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('chosen theme survives a reload and can be switched back', () async {
    SharedPreferences.setMockInitialValues({});
    await AppThemeController.load();
    expect(AppThemeController.mode.value, ThemeMode.light);
    AppThemeController.toggleFrom(Brightness.light);
    await Future<void>.delayed(Duration.zero);
    AppThemeController.mode.value = ThemeMode.light;
    await AppThemeController.load();
    expect(AppThemeController.mode.value, ThemeMode.dark);
    AppThemeController.toggleFrom(Brightness.dark);
    await Future<void>.delayed(Duration.zero);
    await AppThemeController.load();
    expect(AppThemeController.mode.value, ThemeMode.light);
  });
}
