import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/adhkar/domain/entities/adhkar_category.dart';
import 'package:mujahid/features/adhkar/presentation/pages/adhkar_dhikr_page.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_session_store.dart';
import 'package:mujahid/features/adhkar/presentation/widgets/adhkar_counter_dial.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_test_support.dart';

void main() {
  late List<AdhkarCategory> categories;
  late AdhkarCategory morning;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AdhkarCompletionStore.instance.load();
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

  testWidgets('completing a dhikr advances to the next one', (tester) async {
    AdhkarSessionStore.instance.startFresh(morning);
    await pumpAdhkar(tester, AppRoutes.adhkarDhikr('morning', 0));

    expect(find.byType(AdhkarDhikrPage), findsOneWidget);
    expect(find.text(morning.dhikrs[0].title), findsOneWidget);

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

    expect(find.text(morning.dhikrs[1].title), findsOneWidget);
    final page = tester.widget<AdhkarDhikrPage>(find.byType(AdhkarDhikrPage));
    expect(page.index, 1);
  });

  testWidgets('a persisted completion shows a check mark in the dhikr list', (
    tester,
  ) async {
    final store = AdhkarCompletionStore.instance;
    store.markCompleted(morning.dhikrs[0].id);
    AdhkarSessionStore.instance.startFresh(morning);

    await pumpAdhkar(tester, AppRoutes.adhkarSession('morning'));

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('تمت القراءة • يتجدد بعد ٢٤ ساعة'), findsOneWidget);
  });
}
