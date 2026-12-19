import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/battle_type_display.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_cubit.dart';
import '../state/journey_state.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_cubit_scope.dart';
import '../widgets/journey_encouragement_card.dart';
import '../widgets/journey_status_view.dart';
import '../widgets/journey_streak_strip.dart';

// Dark-only palette. Light Mode keeps its existing AppColors/theme values.
const _darkSurface = Color(0xFF171F1F);
const _darkSurfaceRaised = Color(0xFF1E2828);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);

class JourneyHomePage extends StatelessWidget {
  const JourneyHomePage({
    super.key,
    this.battleType,
    this.uid,
    this.repository,
    this.clock,
  });

  /// Optional fallback for direct entry with a battle hint.
  final BattleType? battleType;

  /// Test/preview overrides. Production resolves the signed-in uid itself.
  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;

  @override
  Widget build(BuildContext context) {
    return JourneyCubitScope(
      uid: uid,
      repository: repository,
      clock: clock,
      builder: (context) => _JourneyHomeView(fallbackBattle: battleType),
    );
  }
}

class _JourneyHomeView extends StatefulWidget {
  const _JourneyHomeView({required this.fallbackBattle});

  final BattleType? fallbackBattle;

  @override
  State<_JourneyHomeView> createState() => _JourneyHomeViewState();
}

class _JourneyHomeViewState extends State<_JourneyHomeView> {
  bool _fallbackStarted = false;
  bool _relapseAcknowledged = false;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<JourneyCubit, JourneyState>(
      listenWhen: (previous, current) =>
          current is JourneyNoActive &&
          widget.fallbackBattle != null &&
          !_fallbackStarted,
      listener: (context, state) {
        _fallbackStarted = true;
        context.read<JourneyCubit>().startJourney(widget.fallbackBattle!);
      },
      child: BlocBuilder<JourneyCubit, JourneyState>(
        builder: (context, state) => switch (state) {
          JourneyLoading() => _statusScaffold(
            context,
            const JourneyStatusView(
              loading: true,
              icon: Icons.hourglass_empty_rounded,
              title: 'نجهّز رحلتك',
              message: 'لحظات وتظهر معركتك الحالية.',
            ),
          ),
          JourneyError(:final message) => _statusScaffold(
            context,
            JourneyStatusView(
              icon: Icons.cloud_off_rounded,
              title: 'تعذّر تحميل رحلتك',
              message: message,
              actionLabel: 'حاول مرة أخرى',
              onAction: () => context.read<JourneyCubit>().retry(),
            ),
          ),
          JourneyNoActive() => _statusScaffold(
            context,
            JourneyStatusView(
              icon: Icons.explore_outlined,
              title: 'لم تبدأ رحلتك بعد',
              message:
                  'اختر المعركة التي تريد أن تبدأ بها، وخطوة بخطوة سنمشي معك نحو نسخة أقرب إلى ما تحب.',
              actionLabel: 'اختر معركتك الأولى',
              onAction: () => context.push(AppRoutes.battleSelection),
            ),
          ),
          JourneyReady(:final data) => _ready(context, data),
        },
      ),
    );
  }

  Widget _statusScaffold(BuildContext context, Widget child) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              JourneyCompactHeader(
                title: 'جاهد نفسك',
                subtitle: 'رحلتك الشخصية',
                showBackButton: true,
                onBackPressed: () => _back(context),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ready(BuildContext context, JourneyData data) {
    final battle = data.battleType;
    final status = data.todayState;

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
                      subtitle: battle.arabicLabel,
                      showBackButton: true,
                      onBackPressed: () => _back(context),
                      trailing: _DayChip(dayNumber: data.currentDayNumber),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      child: _JourneySummaryCard(
                        battleLabel: battle.arabicLabel,
                        description: _battleDescription(battle),
                        completedDays: data.totalCompletedDays,
                        elapsedDays: data.progressTotalDays,
                        progress: data.consistency,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => _confirmChangeBattle(context),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: const Text('تغيير معركتي'),
                          style: TextButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                ? _darkSecondaryText
                                : AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 18, 20, 14),
                      child: _SectionHeader(
                        title: 'التزامي اليوم',
                        caption: 'قرار واحد واضح كل يوم',
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                      child: _CommitmentCard(
                        battle: battle,
                        status: status,
                        onAnswer: (completed) {
                          setState(() => _relapseAcknowledged = false);
                          context.read<JourneyCubit>().answerToday(completed);
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                      child:
                          status == JourneyDayState.missed &&
                              !_relapseAcknowledged
                          ? JourneyEncouragementCard(
                              type: JourneyMessageType.relapse,
                              onContinue: () =>
                                  setState(() => _relapseAcknowledged = true),
                            )
                          : const JourneyEncouragementCard(),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                      child: JourneyStreakStrip(data: data),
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

  Future<void> _confirmChangeBattle(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تغيير معركتك؟'),
        content: const Text(
          'ستبدأ معركة جديدة من اليوم الأول، ومسارك السابق يبقى محفوظًا.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('تراجع'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تغيير المعركة'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    // Keep the current journey active while the user decides on a replacement.
    // BattleSelectionPage.startJourney() uses the repository's atomic
    // replace semantics, so cancelling or backing out of that page cannot
    // leave the user without an active journey.
    context.push(AppRoutes.battleSelection);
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
              fontFamily: 'IBMPlexSansArabic',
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
    required this.completedDays,
    required this.elapsedDays,
    required this.progress,
  });

  final String battleLabel;
  final String description;
  final int completedDays;
  final int elapsedDays;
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
                            fontFamily: 'IBMPlexSansArabic',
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
                            fontFamily: 'IBMPlexSansArabic',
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
                            fontFamily: 'IBMPlexSansArabic',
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
                    completedDays: completedDays,
                    elapsedDays: elapsedDays,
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
    required this.completedDays,
    required this.elapsedDays,
  });

  final double progress;
  final int completedDays;
  final int elapsedDays;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final countLabel =
        '${_arabicDigits(completedDays)} من ${_arabicDigits(elapsedDays)} يومًا';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 104,
          height: 104,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                  builder: (context, value, _) => SizedBox(
                    width: 104,
                    height: 104,
                    child: CircularProgressIndicator(
                      value: value,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: isDark
                          ? _darkBorder.withValues(alpha: 0.95)
                          : AppColors.sand.withValues(alpha: 0.18),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.gold,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  countLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? _darkText : AppColors.white,
                    fontSize: 13.5,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'أيام التزامك',
          style: TextStyle(
            color: isDark
                ? _darkSecondaryText
                : AppColors.sand.withValues(alpha: 0.88),
            fontSize: 11.5,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

const _arabicIndicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String _arabicDigits(int value) {
  final digits = value.abs().toString();
  final converted = digits
      .split('')
      .map((digit) => _arabicIndicDigits[int.parse(digit)])
      .join();
  return value < 0 ? '-$converted' : converted;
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
            fontFamily: 'IBMPlexSansArabic',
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
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// The single daily interaction: one clear yes/no about today's commitment.
class _CommitmentCard extends StatelessWidget {
  const _CommitmentCard({
    required this.battle,
    required this.status,
    required this.onAnswer,
  });

  final BattleType battle;
  final JourneyDayState status;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final accent = isDark ? AppColors.gold : AppColors.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? _darkSurface : scheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? _darkBorder
              : scheme.outlineVariant.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.28)
                : AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? _darkSurfaceRaised
                      : accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isDark
                        ? _darkBorder
                        : accent.withValues(alpha: 0.20),
                  ),
                ),
                child: Icon(
                  _battleIcons[battle] ?? Icons.flag_rounded,
                  color: isDark ? _darkSecondaryText : accent,
                  size: 23,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      battle.arabicLabel,
                      style: TextStyle(
                        color: isDark ? _darkText : scheme.onSurface,
                        fontSize: 15.5,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      battle.arabicSubtitle,
                      style: TextStyle(
                        color: isDark
                            ? _darkSecondaryText
                            : scheme.onSurface.withValues(alpha: 0.68),
                        fontSize: 12.5,
                        fontFamily: 'IBMPlexSansArabic',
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
          Divider(
            height: 1,
            color: isDark
                ? _darkBorder.withValues(alpha: 0.7)
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 16),
          Text(
            'هل التزمت بمعركتك اليوم؟',
            style: TextStyle(
              color: isDark ? _darkText : scheme.onSurface,
              fontSize: 14.5,
              fontFamily: 'IBMPlexSansArabic',
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _AnswerOption(
                  key: const ValueKey('journey-answer-yes'),
                  label: 'نعم، التزمت',
                  icon: Icons.check_rounded,
                  positive: true,
                  selected: status == JourneyDayState.completed,
                  onTap: () => onAnswer(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AnswerOption(
                  key: const ValueKey('journey-answer-no'),
                  label: 'لم أستطع اليوم',
                  icon: Icons.remove_rounded,
                  positive: false,
                  selected: status == JourneyDayState.missed,
                  onTap: () => onAnswer(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    super.key,
    required this.label,
    required this.icon,
    required this.positive,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool positive;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    // Missed days use a calm neutral treatment — never a red alarm.
    final selectedColor = positive
        ? AppColors.success
        : (isDark
              ? _darkSecondaryText
              : scheme.onSurface.withValues(alpha: 0.78));
    final foreground = selected
        ? selectedColor
        : (isDark
              ? _darkSecondaryText
              : scheme.onSurface.withValues(alpha: 0.72));
    final background = selected
        ? selectedColor.withValues(alpha: isDark ? 0.16 : 0.10)
        : (isDark
              ? _darkSurfaceRaised
              : scheme.surfaceContainerHighest.withValues(alpha: 0.55));
    final borderColor = selected
        ? selectedColor.withValues(alpha: isDark ? 0.55 : 0.5)
        : (isDark
              ? _darkBorder
              : scheme.outlineVariant.withValues(alpha: 0.55));

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: selected ? 1.4 : 1.1),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 18, color: foreground),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 13,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _battleIcons = <BattleType, IconData>{
  BattleType.maintainPrayer: Icons.mosque_outlined,
  BattleType.dailyQuran: Icons.menu_book_outlined,
  BattleType.quitBadHabit: Icons.block_outlined,
  BattleType.reduceSocialMedia: Icons.phone_android_outlined,
  BattleType.wakeForFajr: Icons.wb_twilight_outlined,
  BattleType.morningEveningAdhkar: Icons.auto_awesome_outlined,
  BattleType.stopWastingTime: Icons.timer_outlined,
  BattleType.followSunnah: Icons.favorite_outline,
};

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
