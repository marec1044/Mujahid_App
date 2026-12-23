import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/features/fajr_companions/presentation/pages/fajr_companions_page.dart';

void main() {
  testWidgets('companions page follows the dark theme', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeData.dark();
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const FajrCompanionsPage()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, theme.scaffoldBackgroundColor);
    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      theme.scaffoldBackgroundColor,
    );
    expect(find.text('صحبة الصلاة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
