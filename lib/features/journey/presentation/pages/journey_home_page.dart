import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/entities/goal.dart';
import '../../domain/services/battle_goals_provider.dart';
import '../../domain/services/battle_type_display.dart';
import '../journey_mock_data.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_encouragement_card.dart';
import '../widgets/journey_streak_strip.dart';

// Dark-only palette. Light Mode keeps its existing AppColors/theme values.
const _darkSurface = Color(0xFF171F1F);
const _darkSurfaceRaised = Color(0xFF1E2828);
const _darkSurfaceMuted = Color(0xFF121919);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);
const _darkMutedText = Color(0xFF8B9B96);

class JourneyHomePage extends StatefulWidget {
  const JourneyHomePage({super.key, this.battleType});

  /// Supplied by Battle Selection via route `extra`. Direct entry falls back
  /// to the default battle so the screen is never orphaned.
  final BattleType? battleType;

  @override
  State<JourneyHomePage> createState() => _JourneyHomePageState();
}

class _JourneyHomePageState extends State<JourneyHomePage> {
  late final BattleType _battle;
  late final List<_FakeGoal> _goals;
  late final Map<String, bool> _completed;

  @override
  void initState() {
    super.initState();
    _battle = widget.battleType ?? BattleType.maintainPrayer;
    final domainGoals = getGoalsForBattle(_battle);
    _goals = [
      for (var i = 0; i < domainGoals.length; i++) _goalView(domainGoals[i], i),
    ];
    // Static mock starting point: the first three (core) goals are done.
    _completed = {for (var i = 0; i < _goals.length; i++) _goals[i].id: i < 3};
  }

  void _toggleGoal(String id) {
    setState(() => _completed[id] = !(_completed[id] ?? false));
  }

  @override
  Widget build(BuildContext context) {
    final completed = _completed.values.where((done) => done).length;
    final total = _goals.length;
    final progress = total == 0 ? 0.0 : completed / total;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: JourneyCompactHeader(
                      title: 'جاهد نفسك',
                      subtitle: _battle.arabicLabel,
                      showBackButton: true,
                      onBackPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(AppRoutes.home);
                        }
                      },
                      trailing: _DayChip(
                        dayNumber: journeyMockHistory.first.day,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      child: _JourneySummaryCard(
                        battleLabel: _battle.arabicLabel,
                        description: _battleDescription(_battle),
                        completed: completed,
                        total: total,
                        progress: progress,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 14),
                      child: const _SectionHeader(
                        title: 'أهداف اليوم',
                        caption: 'خطوات صغيرة، أثر عميق',
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                      child: const JourneyEncouragementCard(),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final goal = _goals[index];
                        final isLast = index == _goals.length - 1;
                        return Column(
                          children: [
                            _GoalTile(
                              goal: goal,
                              completed: _completed[goal.id] ?? false,
                              showDivider: !isLast,
                              onToggle: () => _toggleGoal(goal.id),
                            ),
                            if (!isLast) const SizedBox(height: 8),
                          ],
                        );
                      }, childCount: _goals.length),
                    ),
                  ),
                  // Placed after goals: summary -> message -> goals -> streak stats gives
                  // a natural "act now, then see progress" flow without crowding the top.
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 36),
                      child: JourneyStreakStrip(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.dayNumber});

  final int dayNumber;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? _darkSurfaceRaised
            : AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? _darkBorder
              : AppColors.primary.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.gold,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'اليوم $dayNumber',
            style: TextStyle(
              color: isDark ? _darkText : AppColors.primary,
              fontSize: 12.5,
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _JourneySummaryCard extends StatelessWidget {
  const _JourneySummaryCard({
    required this.battleLabel,
    required this.description,
    required this.completed,
    required this.total,
    required this.progress,
  });

  final String battleLabel;
  final String description;
  final int completed;
  final int total;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? _darkSurfaceRaised : AppColors.primary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: isDark ? 0.16 : 0.26),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.38)
                : AppColors.primary.withValues(alpha: 0.20),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -38,
              top: -46,
              child: IgnorePointer(
                child: Opacity(
                  opacity: isDark ? 0.045 : 0.06,
                  child: const Icon(
                    Icons.mosque_rounded,
                    size: 196,
                    color: AppColors.sand,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: -26,
              bottom: -54,
              child: IgnorePointer(
                child: Opacity(
                  opacity: isDark ? 0.035 : 0.04,
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 132,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'رحلتك الحالية',
                          style: TextStyle(
                            color: isDark
                                ? _darkSecondaryText
                                : AppColors.sand.withValues(alpha: 0.82),
                            fontSize: 12,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Container(
                          width: 32,
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          battleLabel,
                          style: TextStyle(
                            color: isDark ? _darkText : AppColors.white,
                            fontSize: 24,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          style: TextStyle(
                            color: isDark
                                ? _darkSecondaryText
                                : AppColors.sand.withValues(alpha: 0.88),
                            fontSize: 12.5,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w500,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  _CompactProgressRing(
                    progress: progress,
                    completed: completed,
                    total: total,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactProgressRing extends StatelessWidget {
  const _CompactProgressRing({
    required this.progress,
    required this.completed,
    required this.total,
  });

  final double progress;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: CircularProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: isDark
                  ? _darkBorder.withValues(alpha: 0.95)
                  : AppColors.sand.withValues(alpha: 0.18),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${(progress * 100).round()}٪',
                style: TextStyle(
                  color: isDark ? _darkText : AppColors.white,
                  fontSize: 21,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$completed/$total',
                style: TextStyle(
                  color: isDark
                      ? _darkSecondaryText
                      : AppColors.sand.withValues(alpha: 0.88),
                  fontSize: 11.5,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.caption});

  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: isDark ? _darkText : scheme.onSurface,
            fontSize: 19,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 32,
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          caption,
          style: TextStyle(
            color: isDark
                ? _darkSecondaryText
                : scheme.onSurface.withValues(alpha: 0.68),
            fontSize: 12.5,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Decorative presentation details keyed by the domain goal IDs. All other
/// battles fall back to a stable icon/subtitle so every battle renders fully.
const _goalPresentation = <String, ({String subtitle, IconData icon})>{
  'jn_prayer_fard': (
    subtitle: 'أداء الصلوات الخمس في وقتها',
    icon: Icons.mosque_outlined,
  ),
  'jn_prayer_fajr': (
    subtitle: 'أداء صلاة الفجر في وقتها',
    icon: Icons.wb_twilight_rounded,
  ),
  'jn_prayer_quran': (
    subtitle: 'قراءة جزء واحد يومياً',
    icon: Icons.menu_book_rounded,
  ),
  'jn_prayer_sunnah': (
    subtitle: 'صلاة السنن القبلية والبعدية',
    icon: Icons.auto_awesome_rounded,
  ),
  'jn_prayer_dhikr': (
    subtitle: 'أذكار التسبيح والتحميد',
    icon: Icons.spa_rounded,
  ),
};

const _fallbackGoalIcons = <IconData>[
  Icons.check_circle_outlined,
  Icons.auto_awesome_rounded,
  Icons.spa_rounded,
  Icons.menu_book_rounded,
  Icons.trending_up_rounded,
];

_FakeGoal _goalView(Goal goal, int index) {
  final decoration = _goalPresentation[goal.id];
  return _FakeGoal(
    id: goal.id,
    title: goal.title,
    subtitle: decoration?.subtitle ?? 'خطوة يومية في رحلتك',
    icon:
        decoration?.icon ??
        _fallbackGoalIcons[index % _fallbackGoalIcons.length],
    isCore: goal.isCore,
  );
}

const _battleDescriptions = <BattleType, String>{
  BattleType.maintainPrayer: 'كل صلاة تقرّبك أكثر إلى الثبات والسكينة.',
  BattleType.dailyQuran: 'كل آية تقرأها تضيء لك طريقك.',
  BattleType.quitBadHabit: 'كل يوم تختار فيه نفسك، خطوة جديدة.',
  BattleType.reduceSocialMedia: 'وقت أقل على الشاشة، حضور أكثر في يومك.',
  BattleType.wakeForFajr: 'بداية يومك بصلاة الفجر تضبط إيقاعه.',
  BattleType.morningEveningAdhkar: 'ذكر الله في الصباح والمساء سكينة لك.',
  BattleType.stopWastingTime: 'خطوات صغيرة في وقتك تصنع فرقًا كبيرًا.',
  BattleType.followSunnah: 'اتباع السنة طريقك إلى الثبات والسكينة.',
};

String _battleDescription(BattleType battle) =>
    _battleDescriptions[battle] ?? battle.arabicSubtitle;

class _FakeGoal {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isCore;

  const _FakeGoal({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isCore,
  });
}

class _GoalTile extends StatelessWidget {
  final _FakeGoal goal;
  final bool completed;
  final bool showDivider;
  final VoidCallback onToggle;

  const _GoalTile({
    required this.goal,
    required this.completed,
    required this.showDivider,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final goal = this.goal;

    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: completed
                ? (isDark
                      ? _darkSurfaceMuted
                      : AppColors.primary.withValues(alpha: 0.04))
                : (goal.isCore
                      ? (isDark
                            ? _darkSurface
                            : scheme.surface.withValues(alpha: 0.92))
                      : (isDark
                            ? _darkSurfaceMuted
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: 0.55,
                              ))),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: completed
                  ? (isDark
                        ? AppColors.success.withValues(alpha: 0.28)
                        : AppColors.primary.withValues(alpha: 0.18))
                  : (goal.isCore
                        ? (isDark
                              ? _darkBorder
                              : AppColors.primary.withValues(alpha: 0.22))
                        : (isDark
                              ? _darkBorder.withValues(alpha: 0.75)
                              : AppColors.gold.withValues(alpha: 0.28))),
              width: goal.isCore ? 1.4 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: completed ? 0.20 : 0.30)
                    : AppColors.primary.withValues(
                        alpha: completed ? 0.04 : 0.06,
                      ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              splashColor: AppColors.primary.withValues(alpha: 0.04),
              highlightColor: AppColors.primary.withValues(alpha: 0.02),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _GoalLeadingIcon(
                      icon: goal.icon,
                      completed: completed,
                      isCore: goal.isCore,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  style: TextStyle(
                                    color: completed
                                        ? (isDark
                                              ? _darkMutedText
                                              : AppColors.darkText.withValues(
                                                  alpha: 0.55,
                                                ))
                                        : (isDark
                                              ? _darkText
                                              : AppColors.darkText),
                                    fontSize: 15.5,
                                    fontFamily: 'Cairo',
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                    decoration: completed
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                    decorationColor: isDark
                                        ? _darkMutedText.withValues(alpha: 0.7)
                                        : AppColors.secondaryText.withValues(
                                            alpha: 0.7,
                                          ),
                                    decorationThickness: 1.4,
                                  ),
                                  child: Text(goal.title),
                                ),
                              ),
                              if (!goal.isCore) ...[
                                const SizedBox(width: 8),
                                const _OptionalBadge(),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            goal.subtitle,
                            style: TextStyle(
                              color: completed
                                  ? (isDark
                                        ? _darkSecondaryText.withValues(
                                            alpha: 0.82,
                                          )
                                        : AppColors.secondaryText.withValues(
                                            alpha: 0.72,
                                          ))
                                  : (isDark
                                        ? _darkSecondaryText
                                        : AppColors.secondaryText),
                              fontSize: 12.5,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _CompletionIndicator(completed: completed),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Container(
              height: 1,
              color: AppColors.border.withValues(alpha: 0.0),
            ),
          ),
      ],
    );
  }
}

class _GoalLeadingIcon extends StatelessWidget {
  const _GoalLeadingIcon({
    required this.icon,
    required this.completed,
    required this.isCore,
  });

  final IconData icon;
  final bool completed;
  final bool isCore;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isCore ? AppColors.primary : AppColors.gold;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: completed
            ? AppColors.success.withValues(alpha: 0.12)
            : (isDark ? _darkSurfaceRaised : accent.withValues(alpha: 0.10)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: completed
              ? AppColors.success.withValues(alpha: isDark ? 0.30 : 0.35)
              : (isDark ? _darkBorder : accent.withValues(alpha: 0.28)),
        ),
      ),
      child: Icon(
        completed ? Icons.check_rounded : icon,
        size: 22,
        color: completed
            ? AppColors.success
            : (isDark ? _darkSecondaryText : accent),
      ),
    );
  }
}

class _OptionalBadge extends StatelessWidget {
  const _OptionalBadge();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? _darkSurfaceRaised
            : AppColors.gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? _darkBorder : AppColors.gold.withValues(alpha: 0.30),
        ),
      ),
      child: Text(
        'اختياري',
        style: TextStyle(
          color: isDark ? _darkSecondaryText : AppColors.gold,
          fontSize: 10.5,
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }
}

class _CompletionIndicator extends StatelessWidget {
  const _CompletionIndicator({required this.completed});

  final bool completed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: completed
            ? (isDark
                  ? AppColors.success.withValues(alpha: 0.16)
                  : AppColors.primary)
            : Colors.transparent,
        border: Border.all(
          color: completed
              ? (isDark
                    ? AppColors.success.withValues(alpha: 0.60)
                    : AppColors.primary)
              : (isDark
                    ? _darkBorder.withValues(alpha: 0.95)
                    : AppColors.border.withValues(alpha: 0.9)),
          width: 1.6,
        ),
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: completed ? 1 : 0,
        child: Icon(
          Icons.check_rounded,
          size: 16,
          color: isDark ? AppColors.success : Colors.white,
        ),
      ),
    );
  }
}
