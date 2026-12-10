import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_dhikr_page.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_session_store.dart';
import 'package:mujahid/features/adhkar/presentation/widgets/adhkar_counter_dial.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AdhkarCompletionStore.instance.load();
  });

  testWidgets('completing a dhikr advances to the next one', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AdhkarSessionStore.instance.startFresh('morning');

    final router = GoRouter(
      initialLocation: AppRoutes.adhkarDhikr('morning', 0),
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

    expect(find.byType(AdhkarDhikrPage), findsOneWidget);
    expect(find.text('سيد الاستغفار'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(AdhkarCounterDial),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AdhkarCounterDial));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('الرضا بالله'), findsOneWidget);
    final page = tester.widget<AdhkarDhikrPage>(find.byType(AdhkarDhikrPage));
    expect(page.index, 1);
  });

  testWidgets('a persisted completion shows a check mark in the dhikr list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = AdhkarCompletionStore.instance;
    store.markCompleted('morning-istighfar');
    AdhkarSessionStore.instance.startFresh('morning');

    final router = GoRouter(
      initialLocation: AppRoutes.adhkarSession('morning'),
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

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('تمت القراءة • يتجدد بعد ٢٤ ساعة'), findsOneWidget);
  });
}
