import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/presentation/journey_mock_data.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_progress_history_page.dart';
import 'package:mujahid/features/journey/presentation/widgets/journey_encouragement_card.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

JourneyMockDay day(int number, JourneyDayStatus status, {String? date}) =>
    JourneyMockDay(day: number, date: date ?? 'يوم $number', status: status);

Future<void> pumpHistory(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: JourneyProgressHistoryPage(days: List.of(journeyMockHistory)),
    ),
  );
  await _frames(tester);
}

void main() {
  setUp(resetJourneyMockHistory);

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
              find.text('وقعت النهارده؟ ولا يهمك... ارجع وكمل.'),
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
    testWidgets('mock history renders binary day statuses', (tester) async {
      await pumpHistory(tester);

      expect(find.text('كل تقدمي'), findsOneWidget);
      expect(find.text('سجل أيامك في رحلتك'), findsOneWidget);
      expect(find.text('أحافظ على الصلاة'), findsNothing);
      expect(find.text('لا يوجد تقدم مسجل بعد.'), findsNothing);
      expect(find.text('اليوم 15'), findsOneWidget);

      // Today is awaiting an answer; completed and unfinished days use calm,
      // non-judgmental labels. No per-day goal counts and no "فاتك".
      expect(find.text('بانتظار تسجيلك'), findsOneWidget);
      expect(find.text('مكتمل'), findsNWidgets(11));
      expect(find.text('لم يكتمل'), findsNWidgets(3));
      expect(find.text('5/5'), findsNothing);
      expect(find.text('3/5'), findsNothing);
      expect(find.text('جزئي'), findsNothing);
      expect(find.text('فاتك'), findsNothing);
    });

    testWidgets('history follows same-day answer changes', (tester) async {
      setJourneyTodayStatus(JourneyDayStatus.missed);
      await pumpHistory(tester);

      expect(find.text('لم يكتمل'), findsNWidgets(4));
      expect(find.text('مكتمل'), findsNWidgets(11));
      expect(find.text('بانتظار تسجيلك'), findsNothing);

      setJourneyTodayStatus(JourneyDayStatus.completed);
      await pumpHistory(tester);

      expect(find.text('لم يكتمل'), findsNWidgets(3));
      expect(find.text('مكتمل'), findsNWidgets(12));
      expect(find.text('بانتظار تسجيلك'), findsNothing);
    });

    testWidgets('history is newest first even from oldest-first input', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: JourneyProgressHistoryPage(
            days: [
              day(1, JourneyDayStatus.completed),
              day(2, JourneyDayStatus.missed),
              day(3, JourneyDayStatus.completed),
              day(4, JourneyDayStatus.pending),
            ],
          ),
        ),
      );
      await _frames(tester);

      // Today (day 4) is at the top; day 1 is furthest down.
      final newest = tester.getTopLeft(find.text('اليوم 4'));
      final oldest = tester.getTopLeft(find.text('اليوم 1'));
      expect(newest.dy, lessThan(oldest.dy));
    });

    testWidgets('empty history uses the empty state', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: JourneyProgressHistoryPage(days: [])),
      );
      await _frames(tester);

      expect(find.text('لا يوجد تقدم مسجل بعد.'), findsOneWidget);
      expect(find.text('اليوم 15'), findsNothing);
    });

    test('streak and consistency agree with the shared history', () {
      // Today is pending, so the streak ends yesterday and elapsed excludes it.
      expect(journeyMockCurrentStreak, 5);
      expect(journeyMockElapsedDays, 14);
      expect(journeyMockCompletedDays, 11);

      setJourneyTodayStatus(JourneyDayStatus.completed);
      expect(journeyMockCurrentStreak, 6);
      expect(journeyMockElapsedDays, 15);
      expect(journeyMockConsistency, closeTo(12 / 15, 0.0001));

      setJourneyTodayStatus(JourneyDayStatus.missed);
      expect(journeyMockCurrentStreak, 5);
      expect(journeyMockElapsedDays, 15);
      expect(journeyMockConsistency, closeTo(11 / 15, 0.0001));

      resetJourneyMockHistory();
      expect(journeyMockToday!.status, JourneyDayStatus.pending);
      expect(journeyMockCurrentStreak, 5);
    });

    test('started-journey flag is session-only and reset clears it', () {
      expect(journeyMockHasStarted, isFalse);

      markJourneyMockStarted(BattleType.dailyQuran);
      expect(journeyMockHasStarted, isTrue);
      expect(journeyMockStartedBattle, BattleType.dailyQuran);

      resetJourneyMockHistory();
      expect(journeyMockHasStarted, isFalse);
      expect(journeyMockStartedBattle, isNull);
    });

    test('elapsed days zero never divides by zero', () {
      journeyMockHistory
        ..clear()
        ..add(day(1, JourneyDayStatus.pending));

      expect(journeyMockElapsedDays, 0);
      expect(journeyMockCompletedDays, 0);
      expect(journeyMockCurrentStreak, 0);
      expect(journeyMockConsistency, 0);
    });

    test('all past days missed yields zero totals without crashing', () {
      journeyMockHistory
        ..clear()
        ..addAll([
          day(4, JourneyDayStatus.pending),
          day(3, JourneyDayStatus.missed),
          day(2, JourneyDayStatus.missed),
          day(1, JourneyDayStatus.missed),
        ]);

      expect(journeyMockElapsedDays, 3);
      expect(journeyMockCompletedDays, 0);
      expect(journeyMockCurrentStreak, 0);
      expect(journeyMockConsistency, 0);
    });

    test('all days completed yields full consistency', () {
      journeyMockHistory
        ..clear()
        ..addAll([
          for (var i = 5; i >= 1; i--) day(i, JourneyDayStatus.completed),
        ]);

      expect(journeyMockElapsedDays, 5);
      expect(journeyMockCompletedDays, 5);
      expect(journeyMockCurrentStreak, 5);
      expect(journeyMockConsistency, 1);
    });
  });
}
