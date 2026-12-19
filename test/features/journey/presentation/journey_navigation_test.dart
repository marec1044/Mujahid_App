import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/presentation/pages/battle_selection_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_empty_state_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_home_page.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_progress_history_page.dart';

import '../test_support.dart';

const _uid = 'test-user';

// Mirrors the Journey routes declared in app_router.dart. The real router is
// Firebase/auth-gated, so the harness uses the same route definitions and
// injects a shared fake repository without the auth redirect.
GoRouter _buildRouter(FakeJourneyRepository repository) => GoRouter(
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
      builder: (_, _) => JourneyEmptyStatePage(
        uid: _uid,
        repository: repository,
        clock: testClock(),
      ),
    ),
    GoRoute(
      path: AppRoutes.battleSelection,
      builder: (_, _) => BattleSelectionPage(
        uid: _uid,
        repository: repository,
        clock: testClock(),
      ),
    ),
    GoRoute(
      path: AppRoutes.journeyHome,
      builder: (_, state) => JourneyHomePage(
        battleType: state.extra is BattleType
            ? state.extra as BattleType
            : null,
        uid: _uid,
        repository: repository,
        clock: testClock(),
      ),
    ),
    GoRoute(
      path: AppRoutes.journeyProgressHistory,
      builder: (_, _) => JourneyProgressHistoryPage(
        uid: _uid,
        repository: repository,
        clock: testClock(),
      ),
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
  Future<GoRouter> pumpJourney(
    WidgetTester tester,
    FakeJourneyRepository repository,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = _buildRouter(repository);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _frames(tester);
    return router;
  }

  testWidgets('first-time entry starts disabled and forwards chosen battle', (
    tester,
  ) async {
    final repository = freshRepository();
    addTearDown(repository.dispose);
    final router = await pumpJourney(tester, repository);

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
    expect(find.text('قراءة جزء من القرآن كل يوم'), findsOneWidget);
    expect(find.text('هل التزمت بمعركتك اليوم؟'), findsOneWidget);
    expect(find.text('فروض الصلاة'), findsNothing);
    expect(find.text('اليوم 1'), findsOneWidget);
  });

  testWidgets('Back returns through Journey and re-entry opens Journey Home', (
    tester,
  ) async {
    final repository = freshRepository();
    addTearDown(repository.dispose);
    final router = await pumpJourney(tester, repository);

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
    // Starting a journey replaces the stack, so back leaves Journey for Home.
    expect(router.state.uri.path, AppRoutes.home);

    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);
    // Once a journey has started, re-entering Journey opens Journey Home
    // instead of the first-time empty state.
    expect(router.state.uri.path, AppRoutes.journeyHome);
    expect(find.text('رحلتك الحالية'), findsOneWidget);
    expect(find.text('لم تبدأ رحلتك بعد'), findsNothing);
  });

  testWidgets('re-entering Journey after starting opens Journey Home', (
    tester,
  ) async {
    final repository = freshRepository();
    addTearDown(repository.dispose);
    final router = await pumpJourney(tester, repository);

    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);
    await tester.tap(find.text('اختر معركتك الأولى'));
    await _frames(tester);
    await tester.tap(find.text('أحافظ على الصلاة').first);
    await _frames(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'));
    await _frames(tester);
    expect(router.state.uri.path, AppRoutes.journeyHome);

    // Go back to Home and enter Journey again in the same app session.
    router.go(AppRoutes.home);
    await _frames(tester);
    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);

    expect(router.state.uri.path, AppRoutes.journeyHome);
    expect(find.text('رحلتك الحالية'), findsOneWidget);
    expect(find.text('لم تبدأ رحلتك بعد'), findsNothing);
    expect(find.text('أحافظ على الصلاة'), findsWidgets);
  });

  testWidgets('today answer persists after leaving and returning', (
    tester,
  ) async {
    final repository = freshRepository();
    addTearDown(repository.dispose);
    final router = await pumpJourney(tester, repository);

    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);
    await tester.tap(find.text('اختر معركتك الأولى'));
    await _frames(tester);
    await tester.tap(find.text('أحافظ على الصلاة').first);
    await _frames(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'));
    await _frames(tester);

    await tester.tap(find.text('لم أستطع اليوم'));
    await _frames(tester);
    expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);

    router.go(AppRoutes.home);
    await _frames(tester);
    await tester.tap(find.text('ENTER_JOURNEY'));
    await _frames(tester);

    expect(router.state.uri.path, AppRoutes.journeyHome);
    expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);
    expect(find.text('11 يومًا من الالتزام'), findsNothing);

    final journey = await repository.watchActiveJourney().first;
    final answers = await repository.watchDayAnswers(journey!.id).first;
    expect(answers.single.answer, DayAnswerValue.missed);
  });

  testWidgets(
    'changing the battle ends the old journey and starts at day one',
    (tester) async {
      final repository = day15Repository();
      addTearDown(repository.dispose);
      final oldJourney = await repository.watchActiveJourney().first;
      final router = await pumpJourney(tester, repository);

      router.go(AppRoutes.journeyHome);
      await _frames(tester);
      expect(find.text('اليوم 15'), findsOneWidget);

      await tester.tap(find.text('تغيير معركتي'));
      await _frames(tester);
      expect(find.text('تغيير معركتك؟'), findsOneWidget);
      expect(
        find.text(
          'ستبدأ معركة جديدة من اليوم الأول، ومسارك السابق يبقى محفوظًا.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'تغيير المعركة'));
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.battleSelection);

      // Leaving the replacement flow must not end the current journey.
      expect((await repository.watchActiveJourney().first)!.id, oldJourney!.id);
      router.pop();
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.journeyHome);
      expect(find.text('اليوم 15'), findsOneWidget);

      await tester.tap(find.text('تغيير معركتي'));
      await _frames(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'تغيير المعركة'));
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.battleSelection);

      // The previous journey is ended, never deleted: its answers are intact.
      expect(
        await repository.watchDayAnswers(oldJourney.id).first,
        hasLength(14),
      );

      await tester.tap(find.text('أقرأ قرآنًا يوميًا'));
      await _frames(tester);
      await tester.tap(find.widgetWithText(ElevatedButton, 'ابدأ رحلتي'));
      await _frames(tester);

      expect(router.state.uri.path, AppRoutes.journeyHome);
      expect(find.text('أقرأ قرآنًا يوميًا'), findsWidgets);
      expect(find.text('اليوم 1'), findsOneWidget);
      expect(find.text('0 يوم من الالتزام'), findsOneWidget);
      expect(find.text('٠ من ٠ يومًا'), findsOneWidget);
    },
  );

  testWidgets('direct Journey Home entry renders the stored journey', (
    tester,
  ) async {
    final repository = day15Repository();
    addTearDown(repository.dispose);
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
            uid: _uid,
            repository: repository,
            clock: testClock(),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await _frames(tester);

    expect(find.text('أحافظ على الصلاة'), findsWidgets);
    expect(find.text('هل التزمت بمعركتك اليوم؟'), findsOneWidget);
    expect(find.text('فروض الصلاة'), findsNothing);
    expect(find.text('اليوم 15'), findsOneWidget);
  });
}
