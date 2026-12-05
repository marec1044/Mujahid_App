import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../challenge_mock_data.dart';
import '../challenge_navigation.dart';
import '../challenge_widgets.dart';

class ChallengeDailyPage extends StatefulWidget {
  const ChallengeDailyPage({super.key});

  @override
  State<ChallengeDailyPage> createState() => _ChallengeDailyPageState();
}

class _ChallengeDailyPageState extends State<ChallengeDailyPage> {
  @override
  void initState() {
    super.initState();
    ensureChallengeMockInitialized();
    if (!challengeMockHasStarted) {
      scheduleChallengeRedirect(context, AppRoutes.challenge);
    } else if (challengeMockDay31Arrived) {
      scheduleChallengeRedirect(context, AppRoutes.challengeComplete);
    }
  }

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.challenge);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!challengeMockHasStarted || challengeMockDay31Arrived) {
      return const FeaturePageShell(
        currentDestination: null,
        child: SizedBox.shrink(),
      );
    }

    final dayIndex = challengeMockCurrentDayIndex;
    final completed = challengeMockTodayCompletedCount;
    final showCompletionCard =
        challengeMockDay30FullyCompleted && !challengeMockDay31Arrived;

    return FeaturePageShell(
      currentDestination: null,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: kChallengeMaxContentWidth,
            ),
            child: Column(
              children: [
                ChallengeCompactHeader(
                  title:
                      'اليوم ${toArabicDigits(challengeMockCurrentDay)} من ٣٠',
                  subtitle: 'تحدي ٣٠ يوم',
                  showBackButton: true,
                  onBackPressed: _handleBack,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                    children: [
                      _TodaySummaryCard(completed: completed),
                      const SizedBox(height: 26),
                      const ChallengeSectionHeader(
                        title: 'مهام اليوم',
                        caption: 'علّم ما أنجزته اليوم',
                      ),
                      const SizedBox(height: 14),
                      for (var task = 0; task < kChallengeTasks.length; task++)
                        ChallengeTaskTile(
                          title: kChallengeTasks[task],
                          value: challengeMockTaskState[dayIndex][task],
                          onChanged: (value) {
                            final accepted = setChallengeMockTask(
                              dayIndex,
                              task,
                              value,
                            );
                            if (accepted) setState(() {});
                          },
                        ),
                      const SizedBox(height: 22),
                      const ChallengeSectionHeader(
                        title: 'تقدمك الكلي',
                        caption: 'خلال الثلاثين يومًا',
                      ),
                      const SizedBox(height: 14),
                      _OverallProgressCard(
                        total: challengeMockTotalTasksDone,
                        percent: challengeMockOverallPercent,
                        progress: challengeMockOverallProgress,
                      ),
                      const SizedBox(height: 26),
                      const ChallengeSectionHeader(
                        title: 'مسار الثلاثين يومًا',
                        caption: 'نظرة سريعة على أيامك',
                      ),
                      const SizedBox(height: 14),
                      _ChallengeStrip(
                        taskState: challengeMockTaskState,
                        todayIndex: challengeMockCurrentDayIndex,
                        hasStarted: challengeMockHasStarted,
                      ),
                      if (showCompletionCard) ...[
                        const SizedBox(height: 22),
                        const _CompletionCard(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard({required this.completed});

  final int completed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (completed / kChallengeTasksPerDay * 100).round();

    return ChallengeCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إنجاز اليوم',
                  style: TextStyle(
                    color: challengeText(context),
                    fontSize: 18,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 32,
                  height: 3,
                  decoration: BoxDecoration(
                    color: scheme.secondary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${toArabicDigits(completed)} من ٥ مهام',
                  style: TextStyle(
                    color: challengeSecondaryText(context),
                    fontSize: 12.5,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                ChallengeProgressBar(
                  progress: completed / kChallengeTasksPerDay,
                  semanticsLabel: 'شريط إنجاز اليوم',
                  semanticsValue: '${toArabicDigits(percent)}٪',
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          ChallengeProgressRing(
            progress: completed / kChallengeTasksPerDay,
            label: '${toArabicDigits(percent)}٪',
            caption: '${toArabicDigits(completed)}/٥',
            semanticsLabel: 'نسبة إنجاز اليوم',
          ),
        ],
      ),
    );
  }
}

class _OverallProgressCard extends StatelessWidget {
  const _OverallProgressCard({
    required this.total,
    required this.percent,
    required this.progress,
  });

  final int total;
  final int percent;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return ChallengeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${toArabicDigits(total)} من ١٥٠ مهمة',
                  style: TextStyle(
                    color: challengeSecondaryText(context),
                    fontSize: 12.5,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${toArabicDigits(percent)}٪',
                style: TextStyle(
                  color: challengeAccent(context),
                  fontSize: 15,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ChallengeProgressBar(
            progress: progress,
            semanticsLabel: 'نسبة التقدم الكلي',
            semanticsValue: '${toArabicDigits(percent)}٪',
          ),
        ],
      ),
    );
  }
}

class _ChallengeStrip extends StatelessWidget {
  const _ChallengeStrip({
    required this.taskState,
    required this.todayIndex,
    required this.hasStarted,
  });

  final List<List<bool>> taskState;
  final int todayIndex;
  final bool hasStarted;

  @override
  Widget build(BuildContext context) {
    return ChallengeCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var day = 0; day < kChallengeDayCount; day++)
                _DayCell(
                  key: ValueKey('challenge-day-${day + 1}'),
                  dayIndex: day,
                  completed: taskState[day].where((done) => done).length,
                  isToday: hasStarted && day == todayIndex,
                  isUpcoming: !hasStarted || day > todayIndex,
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _StripLegend(label: 'مكتمل', kind: _StripLegendKind.complete),
              _StripLegend(label: 'جزئي', kind: _StripLegendKind.partial),
              _StripLegend(
                label: 'لم يُسجَّل',
                kind: _StripLegendKind.notRecorded,
              ),
              _StripLegend(label: 'اليوم', kind: _StripLegendKind.today),
              _StripLegend(label: 'قادم', kind: _StripLegendKind.upcoming),
            ],
          ),
        ],
      ),
    );
  }
}

enum _StripLegendKind { complete, partial, notRecorded, today, upcoming }

class _StripLegend extends StatelessWidget {
  const _StripLegend({required this.label, required this.kind});

  final String label;
  final _StripLegendKind kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);
    final (Color fill, Color border, double borderWidth) = switch (kind) {
      _StripLegendKind.complete => (
        scheme.secondary.withValues(alpha: isDark ? 0.22 : 0.16),
        scheme.secondary.withValues(alpha: 0.75),
        1.0,
      ),
      _StripLegendKind.partial => (
        scheme.secondary.withValues(alpha: isDark ? 0.12 : 0.08),
        challengeBorder(context),
        1.0,
      ),
      _StripLegendKind.notRecorded => (
        challengeRaisedSurface(context),
        challengeBorder(context),
        1.0,
      ),
      _StripLegendKind.today => (
        challengeRaisedSurface(context),
        scheme.onSurface,
        2.0,
      ),
      _StripLegendKind.upcoming => (
        Colors.transparent,
        challengeBorder(context),
        1.0,
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border, width: borderWidth),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: challengeSecondaryText(context),
            fontSize: 11.5,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.dayIndex,
    required this.completed,
    required this.isToday,
    required this.isUpcoming,
  });

  final int dayIndex;
  final int completed;
  final bool isToday;
  final bool isUpcoming;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);
    final isComplete = completed == kChallengeTasksPerDay;
    final isPartial = completed > 0 && !isComplete;

    final background = isUpcoming
        ? Colors.transparent
        : isComplete
        ? scheme.secondary.withValues(alpha: isDark ? 0.22 : 0.16)
        : isPartial
        ? scheme.secondary.withValues(alpha: isDark ? 0.12 : 0.08)
        : challengeRaisedSurface(context);
    final borderColor = isToday
        ? scheme.onSurface
        : isUpcoming
        ? challengeBorder(context)
        : isComplete
        ? scheme.secondary.withValues(alpha: 0.75)
        : challengeBorder(context);
    final foreground = isUpcoming
        ? challengeMutedText(context)
        : isComplete
        ? (isDark ? scheme.secondary : challengeAccent(context))
        : challengeText(context);
    final statusLabel = isUpcoming
        ? 'قادم'
        : isComplete
        ? 'مكتمل'
        : isPartial
        ? 'جزئي'
        : 'لم يُسجَّل';

    return Semantics(
      container: true,
      label: 'اليوم ${toArabicDigits(dayIndex + 1)}: $statusLabel',
      child: ExcludeSemantics(
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: isToday ? 2 : 1),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                toArabicDigits(dayIndex + 1),
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'Cairo',
                  fontWeight: isToday || isComplete
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: foreground,
                  height: 1.0,
                ),
              ),
              if (isComplete)
                PositionedDirectional(
                  top: 2,
                  end: 2,
                  child: Icon(
                    Icons.check_rounded,
                    size: 10,
                    color: scheme.secondary,
                  ),
                ),
              if (isPartial)
                PositionedDirectional(
                  bottom: 4,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletionCard extends StatelessWidget {
  const _CompletionCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark
            ? challengeSurface(context)
            : scheme.secondary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.secondary.withValues(alpha: isDark ? 0.30 : 0.38),
          width: 1.2,
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: 16,
            bottom: 16,
            child: Container(
              width: 4,
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.secondary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.secondary.withValues(
                            alpha: isDark ? 0.30 : 0.24,
                          ),
                        ),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: challengeAccent(context),
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ما شاء الله، أتممت رحلة الثلاثين يومًا',
                            style: TextStyle(
                              color: challengeText(context),
                              fontSize: 16,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'يمكنك الآن عرض إنجازك.',
                            style: TextStyle(
                              color: challengeSecondaryText(context),
                              fontSize: 13,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ChallengePrimaryButton(
                  label: 'عرض إنجازك',
                  onPressed: () => context.push(AppRoutes.challengeComplete),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
