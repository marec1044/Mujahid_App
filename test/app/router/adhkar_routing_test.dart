import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_categories_page.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_completion_page.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_dhikr_page.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_session_page.dart';

import '../../features/adhkar/adhkar_test_support.dart';

Widget _appAt(String location) {
  final router = GoRouter(initialLocation: location, routes: appRoutes);
  return MaterialApp.router(
    theme: LightTheme.data,
    routerConfig: router,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}

void main() {
  setUp(() async {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.textScaleFactorTestValue = 1;
    await loadAdhkarCategories();
  });

  Future<void> pumpRoute(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_appAt(location));
    await tester.pumpAndSettle();
  }

  testWidgets('/adhkar opens the categories screen', (tester) async {
    await pumpRoute(tester, AppRoutes.adhkar);
    expect(find.byType(AdhkarCategoriesPage), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsOneWidget);
  });

  testWidgets('/adhkar/morning opens the wird screen', (tester) async {
    await pumpRoute(tester, AppRoutes.adhkarSession('morning'));
    expect(find.byType(AdhkarSessionPage), findsOneWidget);
  });

  testWidgets('dhikr and completion routes open their screens', (tester) async {
    await pumpRoute(tester, AppRoutes.adhkarDhikr('morning', 1));
    expect(find.byType(AdhkarDhikrPage), findsOneWidget);

    await pumpRoute(tester, AppRoutes.adhkarComplete('morning'));
    expect(find.byType(AdhkarCompletionPage), findsOneWidget);
  });
}
