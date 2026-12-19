import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/journey.dart';
import 'package:mujahid/features/journey/domain/entities/journey_status.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/domain/services/battle_type_display.dart';
import 'package:mujahid/features/journey/domain/services/journey_derived.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_progress_history_page.dart';
import 'package:mujahid/features/journey/presentation/state/journey_state.dart';
import 'package:mujahid/features/journey/presentation/widgets/journey_encouragement_card.dart';

import '../test_support.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> pumpHistory(
  WidgetTester tester,
  FakeJourneyRepository repository,
) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: JourneyProgressHistoryPage(
        uid: 'test-user',
        repository: repository,
        clock: testClock(),
      ),
    ),
  );
  await _frames(tester);
}

FakeJourneyRepository fourDayRepository() {
  final start = DateTime(2026, 12, 2);
  final repository = FakeJourneyRepository(clock: testClock());
  repository.seedActiveJourney(
    battleType: BattleType.maintainPrayer,
    startDate: start,
    answers: answersFrom(start, [
      DayAnswerValue.completed,
      DayAnswerValue.missed,
      DayAnswerValue.completed,
    ]),
  );
  return repository;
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
    testWidgets('history renders binary day statuses', (tester) async {
      final repository = day15Repository();
      addTearDown(repository.dispose);
      await pumpHistory(tester, repository);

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
      final missed = day15Repository(todayAnswer: DayAnswerValue.missed);
      addTearDown(missed.dispose);
      await pumpHistory(tester, missed);
      expect(find.text('لم يكتمل'), findsNWidgets(4));
      expect(find.text('مكتمل'), findsNWidgets(11));
      expect(find.text('بانتظار تسجيلك'), findsNothing);

      final completed = day15Repository(todayAnswer: DayAnswerValue.completed);
      addTearDown(completed.dispose);
      await pumpHistory(tester, completed);
      expect(find.text('لم يكتمل'), findsNWidgets(3));
      expect(find.text('مكتمل'), findsNWidgets(12));
      expect(find.text('بانتظار تسجيلك'), findsNothing);
    });

    testWidgets('history is newest first even from oldest-first input', (
      tester,
    ) async {
      final repository = fourDayRepository();
      addTearDown(repository.dispose);
      await pumpHistory(tester, repository);

      // Today (day 4) is at the top; day 1 is furthest down.
      final newest = tester.getTopLeft(find.text('اليوم 4'));
      final oldest = tester.getTopLeft(find.text('اليوم 1'));
      expect(newest.dy, lessThan(oldest.dy));
    });

    testWidgets('empty history uses the empty state', (tester) async {
      final repository = freshRepository();
      addTearDown(repository.dispose);
      await pumpHistory(tester, repository);

      expect(find.text('لا يوجد تقدم مسجل بعد.'), findsOneWidget);
      expect(find.text('اليوم 15'), findsNothing);
    });

    test('derived values agree with the seeded history', () async {
      final repository = day15Repository();
      addTearDown(repository.dispose);
      final journey = (await repository.watchActiveJourney().first)!;
      final answers = await repository.watchDayAnswers(journey.id).first;
      final data = JourneyData.from(
        journey: journey,
        answers: answers,
        clock: testClock(),
      );

      // Today is pending, so the streak ends yesterday and the progress total
      // excludes today.
      expect(data.currentStreak, 5);
      expect(data.progressTotalDays, 14);
      expect(data.totalCompletedDays, 11);
      expect(data.consistency, closeTo(11 / 14, 0.0001));
      expect(data.todayState, JourneyDayState.pending);
    });

    test('elapsed days zero never divides by zero', () async {
      final repository = firstDayRepository();
      addTearDown(repository.dispose);
      final journey = (await repository.watchActiveJourney().first)!;
      final data = JourneyData.from(
        journey: journey,
        answers: const [],
        clock: testClock(),
      );

      expect(data.progressTotalDays, 0);
      expect(data.totalCompletedDays, 0);
      expect(data.currentStreak, 0);
      expect(data.consistency, 0);
    });

    test('all past days missed yields zero totals without crashing', () async {
      final repository = allPastMissedRepository();
      addTearDown(repository.dispose);
      final journey = (await repository.watchActiveJourney().first)!;
      final answers = await repository.watchDayAnswers(journey.id).first;
      final data = JourneyData.from(
        journey: journey,
        answers: answers,
        clock: testClock(),
      );

      expect(data.progressTotalDays, 3);
      expect(data.totalCompletedDays, 0);
      expect(data.currentStreak, 0);
      expect(data.consistency, 0);
    });

    test('all days completed yields full consistency', () async {
      final repository = allCompletedRepository();
      addTearDown(repository.dispose);
      final journey = (await repository.watchActiveJourney().first)!;
      final answers = await repository.watchDayAnswers(journey.id).first;
      final data = JourneyData.from(
        journey: journey,
        answers: answers,
        clock: testClock(),
      );

      expect(data.progressTotalDays, 5);
      expect(data.totalCompletedDays, 5);
      expect(data.currentStreak, 5);
      expect(data.consistency, 1);
    });
  });

  group('multiple journey history', () {
    testWidgets(
      'lists active and ended journeys newest first and expands history',
      (tester) async {
        final repository = FakeJourneyRepository(clock: testClock());
        addTearDown(repository.dispose);

        final endedStart = DateTime(2026, 11, 20);
        repository.seedJourney(
          Journey(
            id: 'ended-journey',
            battleType: BattleType.wakeForFajr,
            status: JourneyStatus.ended,
            startedAt: DateTime(2026, 11, 20, 8),
            startDate: endedStart,
            endedAt: DateTime(2026, 11, 22, 20),
          ),
          answersFrom(endedStart, [
            DayAnswerValue.completed,
            DayAnswerValue.completed,
            DayAnswerValue.completed,
          ]),
        );

        final activeStart = DateTime(2026, 12, 2);
        repository.seedActiveJourney(
          battleType: BattleType.maintainPrayer,
          startDate: activeStart,
          answers: answersFrom(activeStart, [
            DayAnswerValue.completed,
            DayAnswerValue.missed,
            DayAnswerValue.completed,
          ]),
        );

        await pumpHistory(tester, repository);

        expect(find.text('أحافظ على الصلاة'), findsNothing);
        expect(find.text('مكتمل'), findsNWidgets(2));
        expect(find.text('لم يكتمل'), findsOneWidget);
        expect(find.text('بانتظار تسجيلك'), findsOneWidget);

        final endedTitle = find.text(BattleType.wakeForFajr.arabicLabel);
        expect(endedTitle, findsOneWidget);
        expect(find.textContaining('انتهت'), findsOneWidget);
        expect(find.text('3 من 3'), findsOneWidget);

        // Active journey rows appear above the ended journey card.
        final newestActive = tester.getTopLeft(find.text('اليوم 4')).dy;
        final endedTop = tester.getTopLeft(endedTitle).dy;
        expect(newestActive, lessThan(endedTop));

        // Ended journeys can be expanded to show their stored day grid.
        await tester.tap(endedTitle);
        await _frames(tester);
        expect(find.textContaining('البداية:'), findsOneWidget);
        expect(find.text('1'), findsWidgets);
      },
    );

    testWidgets('ended journey summary uses its end date, not today', (
      tester,
    ) async {
      final repository = FakeJourneyRepository(clock: testClock());
      addTearDown(repository.dispose);
      final endedStart = DateTime(2026, 11, 20);
      repository.seedJourney(
        Journey(
          id: 'short-ended',
          battleType: BattleType.dailyQuran,
          status: JourneyStatus.ended,
          startedAt: DateTime(2026, 11, 20, 8),
          startDate: endedStart,
          endedAt: DateTime(2026, 11, 22, 20),
        ),
        answersFrom(endedStart, [
          DayAnswerValue.completed,
          DayAnswerValue.missed,
          DayAnswerValue.completed,
        ]),
      );

      await pumpHistory(tester, repository);

      expect(find.text(BattleType.dailyQuran.arabicLabel), findsOneWidget);
      // 2 completed of 3 elapsed days, not of 16 days through today.
      expect(find.text('2 من 3'), findsOneWidget);
      expect(find.textContaining('انتهت'), findsOneWidget);
    });
  });
}
