import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/adhkar/domain/entities/adhkar_category.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_test_support.dart';

void main() {
  late List<AdhkarCategory> categories;
  late AdhkarCategory morning;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    categories = await loadAdhkarCategories();
    morning = categories.firstWhere((category) => category.id == 'morning');
  });

  Future<void> pumpAdhkar(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(initialLocation: location, routes: appRoutes);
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

  testWidgets('dhikr text uses the Hafs font', (tester) async {
    await pumpAdhkar(tester, AppRoutes.adhkarDhikr('morning', 0));

    final dhikr = morning.dhikrs.first;
    expect(find.text(dhikr.title), findsOneWidget);

    final textFinder = find.text(dhikr.text);
    expect(textFinder, findsOneWidget);

    final textWidget = tester.widget<Text>(textFinder);
    expect(textWidget.style?.fontFamily, 'KFGQPCUthmanicHafs');
    expect(textWidget.style?.fontFamilyFallback, contains('IBMPlexSansArabic'));
  });
}
