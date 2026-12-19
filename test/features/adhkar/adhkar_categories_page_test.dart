import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_categories_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_test_support.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await loadAdhkarCategories();
  });

  Future<void> pumpAdhkarCategories(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: AppRoutes.adhkar,
      routes: appRoutes,
    );
    await tester.pumpWidget(
      MaterialApp.router(
        theme: LightTheme.data,
        routerConfig: router,
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('categories page shows the total and lists every category', (
    tester,
  ) async {
    await pumpAdhkarCategories(tester);

    expect(find.byType(AdhkarCategoriesPage), findsOneWidget);
    expect(find.text('٢٩٩ أذكار في ١٤ فئة'), findsOneWidget);
    expect(find.text('الأذكار الصباح والمساء'), findsNothing);
    expect(find.text('أذكار الصباح'), findsWidgets);
    expect(find.text('أذكار المساء'), findsWidgets);
  });
}
