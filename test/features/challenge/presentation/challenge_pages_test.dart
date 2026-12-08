import 'dart:ui' show CheckedState, SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/theme_factory.dart';
import 'package:mujahid/features/challenge/data/repositories/fake_challenge_repository.dart';
import 'package:mujahid/features/challenge/domain/challenge_constants.dart';
import 'package:mujahid/features/challenge/domain/entities/task_record.dart';
import 'package:mujahid/features/challenge/domain/services/challenge_derived.dart';
import 'package:mujahid/features/challenge/presentation/challenge_format.dart';
import 'package:mujahid/features/challenge/presentation/challenge_plural.dart';
import 'package:mujahid/features/challenge/presentation/challenge_widgets.dart';
import 'package:mujahid/features/challenge/presentation/pages/challenge_complete_page.dart';
import 'package:mujahid/features/challenge/presentation/pages/challenge_daily_page.dart';
import 'package:mujahid/features/challenge/presentation/pages/challenge_intro_page.dart';

final _fixedNow = DateTime(2026, 12, 5, 10, 30);

late FakeChallengeRepository _repository;
final List<FakeChallengeRepository> _ownedRepositories = [];

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int _previewCompleted(int zeroBasedDay) => switch (zeroBasedDay % 7) {
  0 || 1 || 2 => 5,
  3 => 3,
  4 => 0,
  5 => 4,
  _ => 2,
};

List<TaskRecord> _previewRecords({
  required int startOffsetDays,
  bool seedPastDays = true,
}) {
  if (!seedPastDays) return const [];
  return [
    for (
      var index = 0;
      index < startOffsetDays && index < kChallengeDayCount;
      index++
    )
      for (final task in ChallengeTask.values.take(_previewCompleted(index)))
        TaskRecord(dayIndex: index + 1, task: task, done: true),
  ];
}

List<TaskRecord> _fullDay(int dayIndex) => [
  for (final task in ChallengeTask.values)
    TaskRecord(dayIndex: dayIndex, task: task, done: true),
];

FakeChallengeRepository _newRepository() {
  final repository = FakeChallengeRepository(clock: () => _fixedNow);
  _ownedRepositories.add(repository);
  return repository;
}

void _resetChallenge({
  int? startOffsetDays,
  bool seedPastDays = true,
  Iterable<TaskRecord> extraRecords = const [],
}) {
  _repository = _newRepository();
  if (startOffsetDays == null) return;

  final today = _dateOnly(_fixedNow);
  final start = DateTime(today.year, today.month, today.day - startOffsetDays);
  _repository.seedActiveChallenge(
    startDate: start,
    records: [
      ..._previewRecords(
        startOffsetDays: startOffsetDays,
        seedPastDays: seedPastDays,
      ),
      ...extraRecords,
    ],
  );
}

GoRouter _buildRouter({required String initial}) => GoRouter(
  initialLocation: initial,
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (_, _) => const Scaffold(body: Text('HOME')),
    ),
    GoRoute(
      path: AppRoutes.challenge,
      builder: (_, _) => ChallengeIntroPage(
        uid: 'test-user',
        repository: _repository,
        clock: () => _fixedNow,
      ),
    ),
    GoRoute(
      path: AppRoutes.challengeDaily,
      builder: (_, _) => ChallengeDailyPage(
        uid: 'test-user',
        repository: _repository,
        clock: () => _fixedNow,
      ),
    ),
    GoRoute(
      path: AppRoutes.challengeComplete,
      builder: (_, _) => ChallengeCompletePage(
        uid: 'test-user',
        repository: _repository,
        clock: () => _fixedNow,
      ),
    ),
  ],
);

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<GoRouter> _pump(
  WidgetTester tester, {
  String initial = AppRoutes.challenge,
  Brightness brightness = Brightness.light,
  double width = 1200,
  double height = 2400,
  double textScale = 1,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _buildRouter(initial: initial);
  addTearDown(router.dispose);

  await _ignoringSharedNavOverflow(() async {
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: ThemeFactory.build(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await _frames(tester);
  });
  return router;
}

List<ChallengeTaskTile> _interactiveTiles(WidgetTester tester) => tester
    .widgetList<ChallengeTaskTile>(find.byType(ChallengeTaskTile))
    .toList();

List<LinearProgressIndicator> _progressBars(WidgetTester tester) => tester
    .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .toList();

CircularProgressIndicator _progressRing(WidgetTester tester) => tester
    .widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));

/// The shared bottom navigation bar overflows at 1.5 text scale (its Quran
/// button Column is taller than the fixed 96dp bar). Challenge must not modify
/// shared widgets, so tests ignore only that known shared overflow and still
/// fail on any Challenge-owned layout problem.
bool _isSharedNavOverflowDetails(FlutterErrorDetails details) =>
    details.toString().contains('mujahid_bottom_navigation_bar.dart');

Future<T> _ignoringSharedNavOverflow<T>(Future<T> Function() body) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (_isSharedNavOverflowDetails(details)) return;
    previous?.call(details);
  };
  try {
    return await body();
  } finally {
    FlutterError.onError = previous;
  }
}

void _expectNoChallengeOverflow(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
}

void main() {
  setUp(() {
    _ownedRepositories.clear();
    _resetChallenge(startOffsetDays: null);
  });

  tearDown(() {
    for (final repository in _ownedRepositories) {
      repository.dispose();
    }
    _ownedRepositories.clear();
  });

  group('intro states', () {
    testWidgets(
      'not started shows a real introduction and a non-interactive preview',
      (tester) async {
        final router = await _pump(tester);

        expect(router.state.uri.path, AppRoutes.challenge);
        expect(find.text('تحدي ٣٠ يوم'), findsOneWidget);
        expect(find.text('تحدي ٣٠ يومًا'), findsOneWidget);
        expect(
          find.text(
            'ثلاثون يومًا، وخمس مهام ثابتة كل يوم. خذها خطوة بخطوة، بلا سرعة وبلا ضغط؛ فقط ثباتك أنت.',
          ),
          findsOneWidget,
        );
        expect(find.text('كيف يعمل التحدي'), findsOneWidget);
        expect(find.text('علّم ما أنجزته كل يوم.'), findsOneWidget);
        expect(
          find.text(
            'لو لم تُكمل يومًا، لا يتوقف التحدي؛ تكمّل من اليوم التالي.',
          ),
          findsOneWidget,
        );
        expect(
          find.text('المنافسة مع نفسك فقط، لا مع أحد غيرك.'),
          findsOneWidget,
        );
        expect(find.text('مهامك اليومية'), findsOneWidget);
        expect(find.byType(ChallengeTaskPreviewList), findsOneWidget);

        // The preview is calm and read-only: no interactive task tiles, no
        // ink response and no toggle styling.
        expect(find.byType(ChallengeTaskTile), findsNothing);
        expect(
          find.descendant(
            of: find.byType(ChallengeTaskPreviewList),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(ChallengeTaskPreviewList),
            matching: find.byType(Checkbox),
          ),
          findsNothing,
        );
        for (final task in kChallengeTasks) {
          expect(
            find.descendant(
              of: find.byType(ChallengeTaskPreviewList),
              matching: find.text(task),
            ),
            findsOneWidget,
          );
        }

        expect(find.text('ابدأ التحدي'), findsOneWidget);
        expect(find.text('أكمل التحدي'), findsNothing);
        expect(find.text('عرض إنجازك'), findsNothing);
        expect(find.textContaining('يوماً'), findsNothing);

        // Tapping a preview row must not start the challenge or navigate.
        await tester.tap(find.text(kChallengeTasks.first));
        await _frames(tester);
        expect(router.state.uri.path, AppRoutes.challenge);
        expect(await _repository.watchActiveChallenge().first, isNull);

        await tester.tap(find.text('ابدأ التحدي'));
        await _frames(tester);

        expect(router.state.uri.path, AppRoutes.challengeDaily);
        expect(find.text('اليوم ١ من ٣٠'), findsOneWidget);
        final active = await _repository.watchActiveChallenge().first;
        expect(active, isNotNull);
        expect(await _repository.watchTaskRecords(active!.id).first, isEmpty);

        final tiles = _interactiveTiles(tester);
        expect(tiles.length, kChallengeTasksPerDay);
        expect(tiles.every((tile) => tile.value == false), isTrue);
      },
    );

    testWidgets(
      'in progress shows a compact continue card without the task list',
      (tester) async {
        _resetChallenge(startOffsetDays: 14);
        await _pump(tester);

        expect(find.text('أكمل التحدي'), findsOneWidget);
        expect(find.text('إنهاء التحدي'), findsOneWidget);
        expect(find.text('اليوم ١٥ من ٣٠'), findsOneWidget);
        expect(find.text('تقدمك الكلي'), findsOneWidget);
        expect(find.byType(ChallengeProgressRing), findsOneWidget);
        expect(find.byType(ChallengeTaskPreviewList), findsNothing);
        expect(find.byType(ChallengeTaskTile), findsNothing);
        for (final task in kChallengeTasks) {
          expect(find.text(task), findsNothing);
        }
        expect(find.text('ابدأ التحدي'), findsNothing);
        expect(find.text('عرض إنجازك'), findsNothing);
        expect(find.textContaining('يوماً'), findsNothing);
      },
    );

    testWidgets('completed shows only the achievement action', (tester) async {
      _resetChallenge(startOffsetDays: 30);
      final router = await _pump(tester);

      expect(find.text('عرض إنجازك'), findsOneWidget);
      expect(
        find.text('أتممت رحلة الثلاثين يومًا. تقبّل الله منك.'),
        findsOneWidget,
      );
      expect(find.byType(ChallengeTaskPreviewList), findsNothing);
      expect(find.byType(ChallengeTaskTile), findsNothing);
      expect(find.text('ابدأ التحدي'), findsNothing);
      expect(find.text('أكمل التحدي'), findsNothing);
      expect(find.textContaining('يوماً'), findsNothing);

      await tester.tap(find.text('عرض إنجازك'));
      await _frames(tester);

      expect(router.state.uri.path, AppRoutes.challengeComplete);
    });

    testWidgets('day 30 at 5/5 also shows the achievement action', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 29, extraRecords: _fullDay(30));
      final router = await _pump(tester);

      expect(find.text('عرض إنجازك'), findsOneWidget);

      await tester.tap(find.text('عرض إنجازك'));
      await _frames(tester);

      expect(router.state.uri.path, AppRoutes.challengeComplete);
    });
  });

  group('daily', () {
    testWidgets('starts unchecked and updates count, percentage and progress', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      final router = await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(find.text('اليوم ١ من ٣٠'), findsOneWidget);
      expect(find.text('٠ من ٥ مهام'), findsOneWidget);
      expect(find.text('٠ من ١٥٠ مهمة'), findsOneWidget);
      expect(find.text('٠٪'), findsNWidgets(2));
      expect(find.textContaining('يوماً'), findsNothing);

      await tester.tap(find.byType(ChallengeTaskTile).first);
      await _frames(tester);

      expect(find.text('١ من ٥ مهام'), findsOneWidget);
      expect(find.text('٢٠٪'), findsOneWidget);
      expect(find.text('١ من ١٥٠ مهمة'), findsOneWidget);
      expect(router.state.uri.path, AppRoutes.challengeDaily);

      for (var task = 1; task < kChallengeTasksPerDay; task++) {
        await tester.tap(find.byType(ChallengeTaskTile).at(task));
        await _frames(tester);
      }

      expect(find.text('٥ من ٥ مهام'), findsOneWidget);
      expect(find.text('١٠٠٪'), findsOneWidget);
      expect(find.text('٥ من ١٥٠ مهمة'), findsOneWidget);
      expect(router.state.uri.path, AppRoutes.challengeDaily);
      expect(find.text('عرض إنجازك'), findsNothing);
    });

    testWidgets('tapping a task label toggles that task', (tester) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      final active = (await _repository.watchActiveChallenge().first)!;
      expect(await _repository.watchTaskRecords(active.id).first, isEmpty);

      await tester.tap(find.text(kChallengeTasks.first));
      await _frames(tester);

      expect(await _repository.watchTaskRecords(active.id).first, [
        TaskRecord(dayIndex: 1, task: ChallengeTask.prayer, done: true),
      ]);
      expect(find.text('١ من ٥ مهام'), findsOneWidget);
      expect(find.text('٢٠٪'), findsOneWidget);
    });

    testWidgets('today ring and both progress bars tween to the new values', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      final initialBars = _progressBars(tester);
      expect(initialBars, hasLength(2));
      expect(initialBars[0].value, closeTo(0, 0.001));
      expect(initialBars[1].value, closeTo(0, 0.001));
      expect(_progressRing(tester).value, closeTo(0, 0.001));

      await tester.tap(find.text(kChallengeTasks.first));
      await tester.pump();

      // The first frame starts from the previous value, so nothing jumps.
      expect(_progressBars(tester)[0].value, closeTo(0, 0.001));
      expect(_progressBars(tester)[1].value, closeTo(0, 0.001));
      expect(_progressRing(tester).value, closeTo(0, 0.001));

      await tester.pump(const Duration(milliseconds: 200));

      // Mid-flight: every fill is between the old and the new value.
      expect(_progressBars(tester)[0].value, greaterThan(0));
      expect(_progressBars(tester)[0].value, lessThan(0.2));
      expect(_progressBars(tester)[1].value, greaterThan(0));
      expect(_progressBars(tester)[1].value, lessThan(1 / 150));
      expect(_progressRing(tester).value, greaterThan(0));
      expect(_progressRing(tester).value, lessThan(0.2));

      await tester.pump(const Duration(milliseconds: 300));

      // Settles on the exact final values.
      expect(_progressBars(tester)[0].value, closeTo(0.2, 0.001));
      expect(_progressBars(tester)[1].value, closeTo(1 / 150, 0.001));
      expect(_progressRing(tester).value, closeTo(0.2, 0.001));
    });

    testWidgets('progress jumps to the final value when animations are off', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      await _pump(
        tester,
        initial: AppRoutes.challengeDaily,
        disableAnimations: true,
      );

      await tester.tap(find.text(kChallengeTasks.first));
      await tester.pump();

      expect(_progressBars(tester)[0].value, closeTo(0.2, 0.001));
      expect(_progressBars(tester)[1].value, closeTo(1 / 150, 0.001));
      expect(_progressRing(tester).value, closeTo(0.2, 0.001));
    });

    testWidgets('partial past days are neutral and the strip is display-only', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 4);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(find.text('مسار الثلاثين يومًا'), findsOneWidget);
      expect(find.text('مكتمل'), findsOneWidget);
      expect(find.text('جزئي'), findsOneWidget);
      expect(find.text('لم يُسجَّل'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('قادم'), findsOneWidget);

      for (final blame in ['فشل', 'فاتك', 'خطأ', 'تحذير', 'لم تنجح']) {
        expect(find.textContaining(blame), findsNothing);
      }

      // Only today's five tasks are interactive.
      expect(_interactiveTiles(tester).length, kChallengeTasksPerDay);
    });

    testWidgets('day 30 at 5/5 shows a calm card without auto navigation', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 29, extraRecords: _fullDay(30));

      final router = await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(router.state.uri.path, AppRoutes.challengeDaily);
      expect(
        find.text('ما شاء الله، أتممت رحلة الثلاثين يومًا'),
        findsOneWidget,
      );
      expect(find.text('يمكنك الآن عرض إنجازك.'), findsOneWidget);
      expect(find.text('عرض إنجازك'), findsOneWidget);

      await tester.tap(find.text('عرض إنجازك'));
      await _frames(tester);

      expect(router.state.uri.path, AppRoutes.challengeComplete);
      expect(
        find.descendant(
          of: find.byType(ChallengeCompletePage),
          matching: find.text('ما شاء الله، أتممت رحلة الثلاثين يومًا'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('back returns to intro within the challenge stack', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      final router = await _pump(tester);

      await tester.tap(find.text('أكمل التحدي'));
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.challengeDaily);

      await tester.tap(find.byTooltip('رجوع'));
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.challenge);
    });

    testWidgets('back falls back to intro when there is no stack', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      final router = await _pump(tester, initial: AppRoutes.challengeDaily);

      await tester.tap(find.byTooltip('رجوع'));
      await _frames(tester);

      expect(router.state.uri.path, AppRoutes.challenge);
    });
  });

  group('end challenge', () {
    testWidgets('asks calmly, keeps records, and returns to not started', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 14);
      final active = (await _repository.watchActiveChallenge().first)!;
      final before = await _repository.watchTaskRecords(active.id).first;
      await _pump(tester);

      await tester.tap(find.text('إنهاء التحدي'));
      await tester.pumpAndSettle();

      expect(find.text('إنهاء التحدي؟'), findsOneWidget);
      expect(
        find.text(
          'تقدر تبدأ تحديًا جديدًا في أي وقت، وتقدمك الحالي يبقى محفوظًا.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(find.text('أكمل التحدي'), findsOneWidget);
      expect(await _repository.watchActiveChallenge().first, isNotNull);

      await tester.tap(find.text('إنهاء التحدي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أنهِ التحدي'));
      await _frames(tester);

      expect(find.text('ابدأ التحدي'), findsOneWidget);
      expect(await _repository.watchActiveChallenge().first, isNull);
      // Ending is not deleting: the abandoned run keeps its records.
      expect(await _repository.watchTaskRecords(active.id).first, before);
    });
  });

  group('guards', () {
    testWidgets('daily redirects to intro when not started, after the frame', (
      tester,
    ) async {
      final router = await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, AppRoutes.challenge);
      expect(find.text('ابدأ التحدي'), findsOneWidget);
    });

    testWidgets('daily redirects to complete once day 31 arrives', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 30);
      final router = await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, AppRoutes.challengeComplete);
    });

    testWidgets(
      'complete redirects to intro when not started, after the frame',
      (tester) async {
        final router = await _pump(
          tester,
          initial: AppRoutes.challengeComplete,
        );

        expect(tester.takeException(), isNull);
        expect(router.state.uri.path, AppRoutes.challenge);
      },
    );

    testWidgets('complete stays guarded before day 30 is complete', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 29);
      final router = await _pump(tester, initial: AppRoutes.challengeComplete);

      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, AppRoutes.challengeDaily);
      expect(find.text('ما شاء الله، أتممت رحلة الثلاثين يومًا'), findsNothing);
    });
  });

  group('complete', () {
    testWidgets('shows real stats with correct Arabic plurals', (tester) async {
      _resetChallenge(startOffsetDays: 30);
      final active = (await _repository.watchActiveChallenge().first)!;
      final records = await _repository.watchTaskRecords(active.id).first;
      final completedDays = challengeFullyCompletedDays(records);
      final totalTasks = challengeTotalTasksDone(records);
      final longestStreak = challengeLongestFullStreak(records);

      final router = await _pump(tester, initial: AppRoutes.challengeComplete);

      expect(
        find.text('ما شاء الله، أتممت رحلة الثلاثين يومًا'),
        findsOneWidget,
      );
      expect(find.text('تقبّل الله منك وثبّتك'), findsOneWidget);
      expect(find.text('العودة للرئيسية'), findsOneWidget);
      expect(find.textContaining('يوماً'), findsNothing);

      expect(find.text(challengeDaysLabel(completedDays)), findsOneWidget);
      expect(find.text(challengeTasksLabel(totalTasks)), findsOneWidget);
      expect(find.text(challengeDaysLabel(longestStreak)), findsOneWidget);

      expect(completedDays, greaterThan(0));
      expect(totalTasks, greaterThan(0));
      expect(longestStreak, greaterThan(1));

      await tester.tap(find.text('العودة للرئيسية'));
      await _frames(tester);
      expect(router.state.uri.path, AppRoutes.home);
    });

    testWidgets('renders the large animated 30 badge', (tester) async {
      _resetChallenge(startOffsetDays: 30);
      await _pump(tester, initial: AppRoutes.challengeComplete);

      expect(find.text('٣٠'), findsOneWidget);
      expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    });
  });

  group('theme and direction', () {
    testWidgets('daily renders RTL in dark mode', (tester) async {
      _resetChallenge(startOffsetDays: 14);
      await _pump(
        tester,
        initial: AppRoutes.challengeDaily,
        brightness: Brightness.dark,
      );

      final element = tester.element(find.text('اليوم ١٥ من ٣٠'));
      expect(Directionality.of(element), TextDirection.rtl);
      expect(Theme.of(element).brightness, Brightness.dark);
      expect(find.text('مسار الثلاثين يومًا'), findsOneWidget);
    });

    testWidgets('complete renders RTL in dark mode', (tester) async {
      _resetChallenge(startOffsetDays: 30);
      await _pump(
        tester,
        initial: AppRoutes.challengeComplete,
        brightness: Brightness.dark,
      );

      final element = tester.element(find.text('٣٠'));
      expect(Directionality.of(element), TextDirection.rtl);
      expect(Theme.of(element).brightness, Brightness.dark);
      expect(find.text('تقبّل الله منك وثبّتك'), findsOneWidget);
    });
  });

  group('semantics', () {
    testWidgets('task toggles expose the task name and completion state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(find.bySemanticsLabel('الصلاة'), findsOneWidget);

      var node = tester.getSemantics(find.text('الصلاة'));
      expect(node.label, 'الصلاة');
      expect(node.value, 'غير مكتمل');
      expect(node.flagsCollection.isChecked, CheckedState.isFalse);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      await tester.tap(find.byType(ChallengeTaskTile).first);
      await _frames(tester);

      node = tester.getSemantics(find.text('الصلاة'));
      expect(node.value, 'مكتمل');
      expect(node.flagsCollection.isChecked, CheckedState.isTrue);

      handle.dispose();
    });

    testWidgets('progress, strip cells and badge expose semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      _resetChallenge(startOffsetDays: 4);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      expect(find.bySemanticsLabel('نسبة إنجاز اليوم'), findsOneWidget);
      expect(find.bySemanticsLabel('نسبة التقدم الكلي'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^اليوم ٥: ')), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^اليوم ٣٠: قادم$')),
        findsOneWidget,
      );

      _resetChallenge(startOffsetDays: 30);
      await _pump(tester, initial: AppRoutes.challengeComplete);

      expect(find.bySemanticsLabel('شارة إتمام ثلاثين يومًا'), findsOneWidget);

      handle.dispose();
    });

    testWidgets('progress semantics keep the final value while animating', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      await _pump(tester, initial: AppRoutes.challengeDaily);

      await tester.tap(find.text(kChallengeTasks.first));
      await tester.pump();

      // The fill is still at the old value, but assistive technology already
      // receives the final number.
      expect(
        tester.getSemantics(find.byType(ChallengeProgressRing)).value,
        '٢٠٪',
      );
      expect(
        tester.getSemantics(find.byType(ChallengeProgressBar).first).value,
        '٢٠٪',
      );
      expect(
        tester.getSemantics(find.byType(ChallengeProgressBar).last).value,
        '١٪',
      );

      handle.dispose();
    });
  });

  group('responsive layout matrix', () {
    const widths = [320.0, 360.0, 412.0, 600.0, 800.0];
    const scales = [1.0, 1.3, 1.5];
    const brightnesses = [Brightness.light, Brightness.dark];

    for (final width in widths) {
      for (final scale in scales) {
        for (final brightness in brightnesses) {
          final label = '${width.toInt()}w ${scale}x ${brightness.name}';

          testWidgets('daily has no layout overflow at $label', (tester) async {
            _resetChallenge(startOffsetDays: 29, extraRecords: _fullDay(30));
            await _pump(
              tester,
              initial: AppRoutes.challengeDaily,
              brightness: brightness,
              width: width,
              height: 800,
              textScale: scale,
            );

            _expectNoChallengeOverflow(tester, 'Daily overflowed at $label');
          });

          testWidgets('complete has no layout overflow at $label', (
            tester,
          ) async {
            _resetChallenge(startOffsetDays: 30);
            await _pump(
              tester,
              initial: AppRoutes.challengeComplete,
              brightness: brightness,
              width: width,
              height: 800,
              textScale: scale,
            );

            _expectNoChallengeOverflow(tester, 'Complete overflowed at $label');
          });
        }
      }
    }
  });

  group('short screens and strip reflow', () {
    testWidgets('daily scrolls to the completion action on a short phone', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 29, extraRecords: _fullDay(30));
      await _pump(
        tester,
        initial: AppRoutes.challengeDaily,
        width: 320,
        height: 600,
        textScale: 1.5,
      );

      _expectNoChallengeOverflow(tester, 'Daily short phone overflow');
      await tester.scrollUntilVisible(find.text('عرض إنجازك'), 200);
      expect(find.text('عرض إنجازك'), findsOneWidget);
    });

    testWidgets('daily scrolls in landscape', (tester) async {
      _resetChallenge(startOffsetDays: 14);
      await _pump(
        tester,
        initial: AppRoutes.challengeDaily,
        width: 640,
        height: 360,
        textScale: 1.3,
      );

      _expectNoChallengeOverflow(tester, 'Daily landscape overflow');
      await tester.scrollUntilVisible(find.text('مسار الثلاثين يومًا'), 200);
      expect(find.text('مسار الثلاثين يومًا'), findsOneWidget);
    });

    testWidgets('complete scrolls to the home action in landscape', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 30);
      await _pump(
        tester,
        initial: AppRoutes.challengeComplete,
        width: 640,
        height: 360,
        textScale: 1.5,
      );

      _expectNoChallengeOverflow(tester, 'Complete landscape overflow');
      await tester.scrollUntilVisible(find.text('العودة للرئيسية'), 200);
      expect(find.text('العودة للرئيسية'), findsOneWidget);
    });

    testWidgets('strip cells stay at least 44dp and reflow on narrow screens', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 4);
      await _pump(
        tester,
        initial: AppRoutes.challengeDaily,
        width: 320,
        height: 800,
        textScale: 1.5,
      );

      _expectNoChallengeOverflow(tester, 'Strip reflow overflow');
      await tester.scrollUntilVisible(find.text('مسار الثلاثين يومًا'), 200);
      await tester.pumpAndSettle();
      for (var day = 1; day <= kChallengeDayCount; day++) {
        final size = tester.getSize(find.byKey(ValueKey('challenge-day-$day')));
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('task tiles grow with text scale instead of clipping', (
      tester,
    ) async {
      _resetChallenge(startOffsetDays: 0, seedPastDays: false);
      final router = _buildRouter(initial: AppRoutes.challengeDaily);
      addTearDown(router.dispose);
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<void> pumpWithScale(double scale) async {
        await _ignoringSharedNavOverflow(() async {
          await tester.pumpWidget(
            MaterialApp.router(
              routerConfig: router,
              theme: ThemeFactory.build(Brightness.light),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          );
          await _frames(tester);
        });
      }

      await pumpWithScale(1);
      final normal = tester
          .getSize(find.byType(ChallengeTaskTile).first)
          .height;

      await pumpWithScale(1.5);
      final large = tester.getSize(find.byType(ChallengeTaskTile).first).height;

      _expectNoChallengeOverflow(tester, 'Task tile text-scale overflow');
      expect(large, greaterThan(normal));
    });
  });
}
