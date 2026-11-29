import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/presentation/journey_mock_data.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_progress_history_page.dart';
import 'package:mujahid/features/journey/presentation/widgets/journey_encouragement_card.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  group('encouragement and relapse states', () {
    for (final brightness in Brightness.values) {
      for (final type in JourneyMessageType.values) {
        testWidgets('$brightness / $type shows its own content', (
          tester,
        ) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 360,
                    child: JourneyEncouragementCard(type: type),
                  ),
                ),
              ),
            ),
          );
          await _frames(tester);

          if (type == JourneyMessageType.relapse) {
            expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);
            expect(
              find.text('وقعت النهارده؟ ولا يهمك... ارجع وكمل'),
              findsOneWidget,
            );
            expect(
              find.widgetWithText(ElevatedButton, 'أكمل رحلتي'),
              findsOneWidget,
            );
          } else {
            expect(find.text('رسالة لك اليوم'), findsOneWidget);
            expect(find.text('استمر، كل خطوة لها أثر'), findsOneWidget);
            expect(find.byType(ElevatedButton), findsNothing);
          }
        });
      }
    }

    testWidgets('relapse CTA invokes onContinue', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: JourneyEncouragementCard(
                  type: JourneyMessageType.relapse,
                  onContinue: () => taps++,
                ),
              ),
            ),
          ),
        ),
      );
      await _frames(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'أكمل رحلتي'));
      await _frames(tester);
      expect(taps, 1);
    });
  });

  group('progress history states', () {
    testWidgets('mock history renders coherent rows', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: JourneyProgressHistoryPage()),
      );
      await _frames(tester);

      expect(find.text('كل تقدمي'), findsOneWidget);
      expect(find.text('سجل أيامك في رحلتك'), findsOneWidget);
      expect(find.text('أحافظ على الصلاة'), findsNothing);
      expect(find.text('لا يوجد تقدم مسجل بعد.'), findsNothing);
      expect(find.text('اليوم 15'), findsOneWidget);
      expect(find.text('5/5'), findsWidgets);
      expect(find.text('3/5'), findsWidgets);
    });

    testWidgets('empty history uses the empty state', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: JourneyProgressHistoryPage(days: [])),
      );
      await _frames(tester);

      expect(find.text('لا يوجد تقدم مسجل بعد.'), findsOneWidget);
      expect(find.text('اليوم 15'), findsNothing);
    });

    test('streak count agrees with the shared history', () {
      expect(journeyMockCurrentStreak, 5);
      expect(
        journeyMockHistory
            .take(5)
            .every((d) => d.status == JourneyDayStatus.completed),
        isTrue,
      );
      expect(journeyMockHistory[5].status, JourneyDayStatus.partial);
    });
  });
}
