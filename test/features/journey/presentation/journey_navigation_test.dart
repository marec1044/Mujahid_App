import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/presentation/pages/battle_selection_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_empty_state_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_home_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_progress_history_page.dart';

// Mirrors the Journey routes declared in app_router.dart. The real router is
// Firebase/auth-gated, so the harness uses the same route definitions and
// widgets without the auth redirect.
GoRouter _buildRouter() => GoRouter(
  initialLocation: AppRoutes.home,
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, _) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => context.go(AppRoutes.journey),
            child: const Text('ENTER_JOURNEY'),
          ),
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.journey,
      builder: (_, _) => const JourneyEmptyStatePage(),
    ),
    GoRoute(
      path: AppRoutes.battleSelection,
      builder: (_, _) => const BattleSelectionPage(),
    ),
    GoRoute(
      path: AppRoutes.journeyHome,
      builder: (_, state) => JourneyHomePage(
        battleType: state.extra is BattleType
            ? state.extra as BattleType
            : null,
      ),
    ),
    GoRoute(
      path: AppRoutes.journeyProgressHistory,
      builder: (_, _) => const JourneyProgressHistoryPage(),
    ),
  ],
);

// JourneyBackground repeats an 18s animation forever; pumpAndSettle never
// settles. Fixed pumps let route transitions complete instead.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
  await _frames(tester);
}

void main() {
  Future<GoRouter> pumpJourney(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = _buildRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _frames(tester);
    return router;
  }

  testWidgets('first-time entry starts disabled and forwards chosen battle', (
    tester,
  ) async {
    final router = await pumpJourney(tester);

    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);
    expect(find.text('لم تبدأ رحلتك بعد'), findsOneWidget);
    expect(router.state.uri.path, AppRoutes.journey);

    await tester.tap(find.text('اختر معركتك الأولى'));
    await _frames(tester);
    expect(find.text('أريد أن...'), findsOneWidget);
    expect(router.state.uri.path, AppRoutes.battleSelection);

    final startButton = find.widgetWithText(ElevatedButton, 'اختر معركة للبدء');
    expect(startButton, findsOneWidget);
    expect(tester.widget<ElevatedButton>(startButton).onPressed, isNull);

    // Pick a non-default battle so the forwarded value is observable.
    await tester.tap(find.text('أقرأ قرآنًا يوميًا'));
    await _frames(tester);
    expect(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'));
    await _frames(tester);

    expect(router.state.uri.path, AppRoutes.journeyHome);
    expect(find.text('أقرأ قرآنًا يوميًا'), findsWidgets);
    expect(find.text('قراءة جزء من القرآن'), findsOneWidget);
    expect(find.text('فروض الصلاة'), findsNothing);
  });

  testWidgets('Back returns through every Journey screen in reverse order', (
    tester,
  ) async {
    final router = await pumpJourney(tester);

    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);
    await tester.tap(find.text('اختر معركتك الأولى'));
    await _frames(tester);
    await tester.tap(find.text('أحافظ على الصلاة').first);
    await _frames(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'));
    await _frames(tester);
    expect(router.state.uri.path, AppRoutes.journeyHome);

    await tester.tap(find.text('عرض كل التقدم'));
    await _frames(tester);
    expect(router.state.uri.path, AppRoutes.journeyProgressHistory);
    expect(find.text('كل تقدمي'), findsOneWidget);

    await _back(tester);
    expect(router.state.uri.path, AppRoutes.journeyHome);
    expect(find.text('رحلتك الحالية'), findsOneWidget);

    await _back(tester);
    expect(router.state.uri.path, AppRoutes.battleSelection);
    expect(find.text('أريد أن...'), findsOneWidget);

    await _back(tester);
    expect(router.state.uri.path, AppRoutes.journey);
    expect(find.text('لم تبدأ رحلتك بعد'), findsOneWidget);
  });

  testWidgets('direct Journey Home entry falls back to the default battle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: AppRoutes.journeyHome,
      routes: [
        GoRoute(
          path: AppRoutes.journeyHome,
          builder: (_, state) => JourneyHomePage(
            battleType: state.extra is BattleType
                ? state.extra as BattleType
                : null,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _frames(tester);

    expect(find.text('أحافظ على الصلاة'), findsWidgets);
    expect(find.text('فروض الصلاة'), findsOneWidget);
  });
}
