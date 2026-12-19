import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/good_deeds/presentation/pages/good_deeds_page.dart';
import 'package:mujahid/features/good_deeds/presentation/state/tasbih_history_store.dart';
import 'package:mujahid/features/good_deeds/presentation/widgets/tasbih_digital_counter.dart';
import 'package:mujahid/features/good_deeds/presentation/widgets/tasbih_history_sheet.dart';
import 'package:mujahid/features/good_deeds/presentation/widgets/tasbih_progress_ring.dart';
import 'package:mujahid/shared/widgets/worship_skyline.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpMisbaha(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: AppRoutes.goodDeeds,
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

  testWidgets('/good-deeds opens the custom dhikr input by default', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    expect(find.byType(GoodDeedsPage), findsOneWidget);
    expect(find.text('سبّح بذكرك'), findsOneWidget);
    expect(find.text('بعد الصلاة'), findsNothing);
    expect(find.byType(WorshipSkyline), findsOneWidget);
  });

  testWidgets('a suggested dhikr fills the input without counting', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.tap(find.widgetWithText(ActionChip, 'سبحان الله'));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'سبحان الله',
    );
    expect(find.text('ابدأ التسبيح'), findsOneWidget);
    expect(find.byType(TasbihProgressRing), findsNothing);

    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.textContaining('المجموع ٠ من ٣٣'), findsOneWidget);
  });

  testWidgets('the user writes a dhikr and counts it', (tester) async {
    await pumpMisbaha(tester);

    await tester.enterText(
      find.byType(TextField),
      'سُبْحَانَ اللهِ وَبِحَمْدِهِ',
    );
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.text('سُبْحَانَ اللهِ وَبِحَمْدِهِ'), findsOneWidget);
    expect(find.text('٣٣ مرة'), findsOneWidget);
    expect(find.textContaining('المجموع ٠ من ٣٣'), findsOneWidget);

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    await tester.tap(ring);
    await tester.pump();

    expect(find.textContaining('المجموع ١ من ٣٣'), findsOneWidget);
  });

  testWidgets('the custom target can be changed to 100', (tester) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('١٠٠ مرة'));
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.text('١٠٠ مرة'), findsOneWidget);
    expect(find.textContaining('المجموع ٠ من ١٠٠'), findsOneWidget);
  });

  testWidgets('the unlimited target keeps counting past any limit', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'سبحان الله وبحمده');
    await tester.pump();
    await tester.tap(find.text('بلا حدود'));
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.textContaining('المجموع ٠ تسبيحة'), findsOneWidget);

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(ring);
      await tester.pump();
    }

    expect(find.textContaining('المجموع ٣ تسبيحة'), findsOneWidget);
    expect(find.text('تمّ ذكرك'), findsNothing);
    expect(find.text('بلا حدود'), findsWidgets);
  });

  testWidgets('saving a count adds it to the dated history log', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    await tester.tap(ring);
    await tester.pump();
    await tester.tap(ring);
    await tester.pump();

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(TasbihHistoryStore.storageKey), isNotNull);

    await tester.tap(find.byTooltip('سجل التسبيحات'));
    await tester.pumpAndSettle();

    expect(find.text('سجل التسبيحات'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('أستغفر الله'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(TasbihHistorySheet),
        matching: find.text('من ٣٣'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('completing the target opens the closing screen', (tester) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    for (var i = 0; i < 33; i++) {
      await tester.tap(ring);
      await tester.pump();
    }

    expect(find.text('تمّ ذكرك'), findsOneWidget);
    expect(find.text('أستغفر الله'), findsOneWidget);
    expect(find.text('٣٣ من ٣٣'), findsOneWidget);
  });

  testWidgets('leaving and reopening starts a fresh in-memory session', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'لا حول ولا قوة إلا بالله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await tester.tap(ring);
      await tester.pump();
    }
    expect(find.textContaining('المجموع ١٢ من ٣٣'), findsOneWidget);

    await pumpMisbaha(tester);

    expect(find.text('سبّح بذكرك'), findsOneWidget);
    expect(find.textContaining('المجموع ١٢ من ٣٣'), findsNothing);
  });

  testWidgets('changing the dhikr returns to the writing screen', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'سبحان الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تغيير الذكر'));
    await tester.pumpAndSettle();

    expect(find.text('سبّح بذكرك'), findsOneWidget);
    expect(find.text('ابدأ التسبيح'), findsOneWidget);
  });

  testWidgets('only the tasbih ring counts, not the whole screen', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    final ring = find.byType(TasbihProgressRing);
    await tester.ensureVisible(ring);
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.tap(ring);
      await tester.pump();
    }
    expect(find.textContaining('المجموع ٥ من ٣٣'), findsOneWidget);

    await tester.tap(find.text('السبحة'));
    await tester.pump();
    expect(find.textContaining('المجموع ٥ من ٣٣'), findsOneWidget);

    await tester.tap(find.byType(TasbihProgressRing));
    await tester.pump();
    expect(find.textContaining('المجموع ٦ من ٣٣'), findsOneWidget);
  });

  testWidgets('the top toggle switches to the digital counter and back', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    final footerTop = tester.getTopLeft(find.text('تصفير')).dy;

    await tester.tap(find.byTooltip('السبحة الرقمية'));
    await tester.pumpAndSettle();

    expect(find.byType(TasbihDigitalCounter), findsOneWidget);
    expect(find.byTooltip('سبّح'), findsOneWidget);
    expect(tester.getTopLeft(find.text('تصفير')).dy, footerTop);

    await tester.tap(find.byTooltip('سبّح'));
    await tester.pump();

    expect(find.textContaining('المجموع ١ من ٣٣'), findsOneWidget);

    await tester.tap(find.byTooltip('سبحة الخرز'));
    await tester.pumpAndSettle();

    expect(find.byType(TasbihProgressRing), findsOneWidget);
    expect(find.textContaining('المجموع ١ من ٣٣'), findsOneWidget);
    expect(tester.getTopLeft(find.text('تصفير')).dy, footerTop);
  });

  testWidgets('chosen sibha style is saved and restored after reopening', (
    tester,
  ) async {
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'سبحان الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('السبحة الرقمية'));
    await tester.pumpAndSettle();

    expect(find.byType(TasbihDigitalCounter), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('good_deeds.preferred_tasbih_style'),
      'digital',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.byType(TasbihDigitalCounter), findsOneWidget);
    expect(find.byType(TasbihProgressRing), findsNothing);
  });

  testWidgets('a saved digital style is applied on first open', (tester) async {
    SharedPreferences.setMockInitialValues({
      'good_deeds.preferred_tasbih_style': 'digital',
    });
    await pumpMisbaha(tester);

    await tester.enterText(find.byType(TextField), 'أستغفر الله');
    await tester.pump();
    await tester.tap(find.text('ابدأ التسبيح'));
    await tester.pumpAndSettle();

    expect(find.byType(TasbihDigitalCounter), findsOneWidget);
    expect(find.byTooltip('سبّح'), findsOneWidget);
  });
}
