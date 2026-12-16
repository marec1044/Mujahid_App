import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/app/theme/app_colors.dart';
import 'package:mujahid/features/journey/data/repositories/fake_journey_repository.dart';
import 'package:mujahid/features/journey/domain/entities/battle_type.dart';
import 'package:mujahid/features/journey/domain/entities/day_answer.dart';
import 'package:mujahid/features/journey/presentation/pages/journey_home_page.dart';

import '../test_support.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<DayAnswer?> _todayAnswer(FakeJourneyRepository repository) async {
  final journey = await repository.watchActiveJourney().first;
  if (journey == null) return null;
  final answers = await repository.watchDayAnswers(journey.id).first;
  for (final answer in answers) {
    if (answer.date == DateTime(2026, 12, 5)) return answer;
  }
  return null;
}

Future<void> pumpHome(
  WidgetTester tester, {
  BattleType? battleType,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  FakeJourneyRepository? repository,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final resolvedRepository =
      repository ??
      day15Repository(battleType: battleType ?? BattleType.maintainPrayer);
  if (repository == null) addTearDown(resolvedRepository.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: disableAnimations),
          child: JourneyHomePage(
            battleType: battleType,
            uid: 'test-user',
            repository: resolvedRepository,
            clock: testClock(),
          ),
        ),
      ),
    ),
  );
  await _frames(tester);
}

/// Reads the `selected` semantics flag of one answer button.
bool answerSelected(WidgetTester tester, String key) {
  final semantics = tester.widget<Semantics>(
    find
        .descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(Semantics),
        )
        .first,
  );
  return semantics.properties.selected ?? false;
}

void main() {
  group('single daily commitment', () {
    testWidgets('today starts pending with one yes/no question, no checklist', (
      tester,
    ) async {
      await pumpHome(tester);

      expect(find.text('اليوم 15'), findsOneWidget);
      expect(find.text('هل التزمت بمعركتك اليوم؟'), findsOneWidget);
      expect(find.text('نعم، التزمت'), findsOneWidget);
      expect(find.text('لم أستطع اليوم'), findsOneWidget);

      // A fresh pending day never pre-selects an answer.
      expect(answerSelected(tester, 'journey-answer-yes'), isFalse);
      expect(answerSelected(tester, 'journey-answer-no'), isFalse);

      // The old labels and multi-goal checklist must be gone.
      expect(find.text('نعم، أنجزت'), findsNothing);
      expect(find.text('لم أُنجز'), findsNothing);
      expect(find.text('أهداف اليوم'), findsNothing);
      expect(find.text('فروض الصلاة'), findsNothing);
      expect(find.text('السنن الرواتب'), findsNothing);
      expect(find.text('3/5'), findsNothing);
      expect(find.text('60٪'), findsNothing);

      // Primary number is total completed days; streak is secondary.
      expect(find.text('11 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 5 أيام'), findsOneWidget);
      expect(find.text('5 أيام متتالية'), findsNothing);
      expect(find.text('ثباتك في آخر 7 أيام'), findsNothing);

      // Pending today: elapsed = past days only, completed = 11.
      expect(find.text('١١ من ١٤ يومًا'), findsOneWidget);
      expect(find.text('أيام التزامك'), findsOneWidget);
      expect(find.textContaining('٪'), findsNothing);

      // Pending shows the regular encouragement, not the relapse message.
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsNothing);
    });

    testWidgets(
      'selection appears only after a tap and switching still works',
      (tester) async {
        final repository = day15Repository();
        addTearDown(repository.dispose);
        await pumpHome(tester, repository: repository);

        await tester.tap(find.text('نعم، التزمت'));
        await _frames(tester);
        expect(answerSelected(tester, 'journey-answer-yes'), isTrue);
        expect(answerSelected(tester, 'journey-answer-no'), isFalse);
        expect(
          (await _todayAnswer(repository))?.answer,
          DayAnswerValue.completed,
        );

        await tester.tap(find.text('لم أستطع اليوم'));
        await _frames(tester);
        expect(answerSelected(tester, 'journey-answer-yes'), isFalse);
        expect(answerSelected(tester, 'journey-answer-no'), isTrue);
        expect((await _todayAnswer(repository))?.answer, DayAnswerValue.missed);
      },
    );

    testWidgets('summary ring animates 400ms and respects reduced motion', (
      tester,
    ) async {
      await pumpHome(tester);
      final animated = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(animated.duration, const Duration(milliseconds: 400));
      expect(animated.curve, Curves.easeOut);

      await pumpHome(tester, disableAnimations: true);
      final reduced = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(reduced.duration, Duration.zero);
    });

    testWidgets('streak strip puts the oldest day right and today left', (
      tester,
    ) async {
      await pumpHome(tester);

      // The seven newest days are 9..15; in RTL the oldest sits furthest right.
      final oldest = tester.getTopLeft(
        find.byKey(const ValueKey('journey-streak-day-9')),
      );
      final today = tester.getTopLeft(
        find.byKey(const ValueKey('journey-streak-day-15')),
      );
      expect(oldest.dx, greaterThan(today.dx));

      // Only today carries the «اليوم» label, and it sits under today.
      expect(find.text('اليوم'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('journey-streak-day-15')),
          matching: find.text('اليوم'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('pending today is amber and dashed while missed stays gray', (
      tester,
    ) async {
      await pumpHome(tester);

      final pending = find.byKey(const ValueKey('journey-streak-day-15'));
      final missed = find.byKey(const ValueKey('journey-streak-day-9'));
      final pendingBox = tester.widget<Container>(
        find.descendant(of: pending, matching: find.byType(Container)).first,
      );
      final missedBox = tester.widget<Container>(
        find.descendant(of: missed, matching: find.byType(Container)).first,
      );
      expect(
        (pendingBox.decoration! as BoxDecoration).color,
        AppColors.gold.withValues(alpha: 0.20),
      );
      expect(
        (missedBox.decoration! as BoxDecoration).color,
        Theme.of(
          tester.element(missed),
        ).colorScheme.outlineVariant.withValues(alpha: 0.35),
      );

      final pendingPaint = tester.widget<CustomPaint>(
        find.descendant(of: pending, matching: find.byType(CustomPaint)).first,
      );
      final missedPaint = tester.widget<CustomPaint>(
        find.descendant(of: missed, matching: find.byType(CustomPaint)).first,
      );
      expect(pendingPaint.painter, isNotNull);
      expect(missedPaint.painter, isNull);
    });

    testWidgets('streak dots stay compact on wide tablet layouts', (
      tester,
    ) async {
      await pumpHome(tester);

      final circle = tester.getSize(
        find.descendant(
          of: find.byKey(const ValueKey('journey-streak-day-15')),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(circle.width, lessThanOrEqualTo(40));
    });

    testWidgets('"yes" completes today and updates totals and consistency', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('نعم، التزمت'));
      await _frames(tester);

      expect(find.text('12 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 6 أيام'), findsOneWidget);
      expect(find.text('١٢ من ١٥ يومًا'), findsOneWidget);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsNothing);
    });

    testWidgets('"no" keeps the total and replaces the streak calmly', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('لم أستطع اليوم'));
      await _frames(tester);

      // Total completed days never reset.
      expect(find.text('11 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsOneWidget);
      expect(find.text('سلسلة حالية: 5 أيام'), findsNothing);
      expect(find.text('١١ من ١٥ يومًا'), findsOneWidget);

      // No loss/blame wording anywhere.
      expect(find.textContaining('انكسر'), findsNothing);
      expect(find.textContaining('خسر'), findsNothing);
      expect(find.textContaining('فاتك'), findsNothing);
      expect(find.text('0 أيام متتالية'), findsNothing);

      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);
      expect(
        find.text('وقعت النهارده؟ ولا يهمك... ارجع وكمل.'),
        findsOneWidget,
      );
      expect(find.text('رسالة لك اليوم'), findsNothing);
    });

    testWidgets('acknowledging the relapse message restores the regular card', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('لم أستطع اليوم'));
      await _frames(tester);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'أكمل رحلتي'));
      await _frames(tester);

      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsNothing);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsOneWidget);
    });

    testWidgets('completed → missed → completed stays coherent', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('نعم، التزمت'));
      await _frames(tester);
      expect(find.text('12 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 6 أيام'), findsOneWidget);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);

      await tester.tap(find.text('لم أستطع اليوم'));
      await _frames(tester);
      expect(find.text('11 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsOneWidget);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);

      await tester.tap(find.text('نعم، التزمت'));
      await _frames(tester);
      expect(find.text('12 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 6 أيام'), findsOneWidget);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsNothing);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
    });

    testWidgets('missed → completed also restores the regular card', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.text('لم أستطع اليوم'));
      await _frames(tester);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsOneWidget);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsOneWidget);

      await tester.tap(find.text('نعم، التزمت'));
      await _frames(tester);
      expect(find.text('سلسلة حالية: 6 أيام'), findsOneWidget);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsNothing);
      expect(find.text('لطيف مع نفسك، ثابت في طريقك'), findsNothing);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
    });

    testWidgets('first day pending never divides by zero', (tester) async {
      final repository = firstDayRepository();
      addTearDown(repository.dispose);
      await pumpHome(tester, repository: repository);

      expect(find.text('0 يوم من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 0 أيام'), findsOneWidget);
      expect(find.text('٠ من ٠ يومًا'), findsOneWidget);
      expect(find.text('رسالة لك اليوم'), findsOneWidget);
    });

    testWidgets('all past days missed shows calm zeros and no crash', (
      tester,
    ) async {
      final repository = allPastMissedRepository();
      addTearDown(repository.dispose);
      await pumpHome(tester, repository: repository);

      expect(find.text('0 يوم من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 0 أيام'), findsOneWidget);
      expect(find.text('٠ من ٣ يومًا'), findsOneWidget);
      expect(find.textContaining('انكسر'), findsNothing);
      expect(find.textContaining('خسر'), findsNothing);

      await tester.tap(find.text('لم أستطع اليوم'));
      await _frames(tester);

      expect(find.text('0 يوم من الالتزام'), findsOneWidget);
      expect(find.text('سلسلتك القادمة تبدأ غدًا'), findsOneWidget);
      expect(find.text('٠ من ٤ يومًا'), findsOneWidget);
      expect(find.text('0 أيام متتالية'), findsNothing);
      expect(find.textContaining('انكسر'), findsNothing);
      expect(find.textContaining('خسر'), findsNothing);
    });

    testWidgets('all days completed shows full consistency', (tester) async {
      final repository = allCompletedRepository();
      addTearDown(repository.dispose);
      await pumpHome(tester, repository: repository);

      expect(find.text('5 أيام من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 5 أيام'), findsOneWidget);
      expect(find.text('٥ من ٥ يومًا'), findsOneWidget);
    });

    testWidgets('selected battle drives the commitment in dark mode', (
      tester,
    ) async {
      final repository = day15Repository(battleType: BattleType.wakeForFajr);
      addTearDown(repository.dispose);
      await pumpHome(
        tester,
        battleType: BattleType.wakeForFajr,
        brightness: Brightness.dark,
        repository: repository,
      );

      expect(find.text('أستيقظ للفجر'), findsWidgets);
      expect(find.text('الاستيقاظ لصلاة الفجر في وقتها'), findsOneWidget);
      expect(find.text('فروض الصلاة'), findsNothing);
      expect(find.text('11 يومًا من الالتزام'), findsOneWidget);
      expect(find.text('سلسلة حالية: 5 أيام'), findsOneWidget);
      expect(find.text('١١ من ١٤ يومًا'), findsOneWidget);
    });
  });
}
