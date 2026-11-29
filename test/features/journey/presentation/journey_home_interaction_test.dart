import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_home_page.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> pumpHome(
  WidgetTester tester, {
  BattleType? battleType,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: JourneyHomePage(battleType: battleType),
    ),
  );
  await _frames(tester);
}

void main() {
  group('goal completion and progress stay consistent', () {
    testWidgets('toggling a goal updates counts, then undo restores them', (
      tester,
    ) async {
      await pumpHome(tester);

      expect(find.text('اليوم 15'), findsOneWidget);
      expect(find.text('3/5'), findsOneWidget);
      expect(find.text('60٪'), findsOneWidget);

      await tester.tap(find.text('السنن الرواتب'));
      await _frames(tester);
      expect(find.text('4/5'), findsOneWidget);
      expect(find.text('80٪'), findsOneWidget);

      await tester.tap(find.text('السنن الرواتب'));
      await _frames(tester);
      expect(find.text('3/5'), findsOneWidget);
      expect(find.text('60٪'), findsOneWidget);
    });

    testWidgets('all-complete, all-pending and re-complete states', (
      tester,
    ) async {
      await pumpHome(tester);

      // Undo the three seeded core goals.
      for (final title in ['فروض الصلاة', 'الاستيقاظ للفجر', 'قراءة القرآن']) {
        await tester.tap(find.text(title));
        await _frames(tester);
      }
      expect(find.text('0/5'), findsOneWidget);
      expect(find.text('0٪'), findsOneWidget);

      // Complete every goal.
      for (final title in [
        'فروض الصلاة',
        'الاستيقاظ للفجر',
        'قراءة القرآن',
        'السنن الرواتب',
        'الأذكار بعد الصلاة',
      ]) {
        await tester.tap(find.text(title));
        await _frames(tester);
      }
      expect(find.text('5/5'), findsOneWidget);
      expect(find.text('100٪'), findsOneWidget);
    });

    testWidgets(
      'selected battle drives both header and goal list in dark mode',
      (tester) async {
        await pumpHome(
          tester,
          battleType: BattleType.wakeForFajr,
          brightness: Brightness.dark,
        );

        expect(find.text('أستيقظ للفجر'), findsWidgets);
        expect(find.text('الاستيقاظ لصلاة الفجر'), findsOneWidget);
        expect(find.text('فروض الصلاة'), findsNothing);
        expect(find.text('3/5'), findsOneWidget);
        expect(find.text('60٪'), findsOneWidget);
      },
    );
  });
}
