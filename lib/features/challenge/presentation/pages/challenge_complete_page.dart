import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/services/challenge_derived.dart';
import '../challenge_navigation.dart';
import '../challenge_plural.dart';
import '../challenge_widgets.dart';
import '../state/challenge_cubit.dart';
import '../state/challenge_state.dart';
import '../widgets/challenge_cubit_scope.dart';

class ChallengeCompletePage extends StatefulWidget {
  const ChallengeCompletePage({
    super.key,
    this.uid,
    this.repository,
    this.clock,
  });

  /// Test/preview overrides. Production resolves the signed-in uid itself.
  final String? uid;
  final ChallengeRepository? repository;
  final ChallengeClock? clock;

  @override
  State<ChallengeCompletePage> createState() => _ChallengeCompletePageState();
}

class _ChallengeCompletePageState extends State<ChallengeCompletePage> {
  @override
  Widget build(BuildContext context) {
    return ChallengeCubitScope(
      uid: widget.uid,
      repository: widget.repository,
      clock: widget.clock,
      builder: (context) => const _ChallengeCompleteView(),
    );
  }
}

class _ChallengeCompleteView extends StatefulWidget {
  const _ChallengeCompleteView();

  @override
  State<_ChallengeCompleteView> createState() => _ChallengeCompleteViewState();
}

class _ChallengeCompleteViewState extends State<_ChallengeCompleteView> {
  bool _redirectScheduled = false;

  String? _redirectTarget(ChallengeState state) {
    return switch (state) {
      ChallengeNotStarted() => AppRoutes.challenge,
      ChallengeInProgress() => AppRoutes.challengeDaily,
      _ => null,
    };
  }

  void _scheduleRedirect(String location) {
    if (_redirectScheduled) return;
    _redirectScheduled = true;
    scheduleChallengeRedirect(context, location);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ChallengeCubit, ChallengeState>(
      listenWhen: (_, current) => _redirectTarget(current) != null,
      listener: (context, state) {
        final target = _redirectTarget(state);
        if (target != null) _scheduleRedirect(target);
      },
      child: BlocBuilder<ChallengeCubit, ChallengeState>(
        builder: (context, state) {
          final target = _redirectTarget(state);
          if (target != null) {
            _scheduleRedirect(target);
            return const FeaturePageShell(
              currentDestination: null,
              child: SizedBox.shrink(),
            );
          }

          return switch (state) {
            ChallengeLoading() => _statusScaffold(
              const ChallengeStatusView(
                loading: true,
                icon: Icons.hourglass_empty_rounded,
                title: 'نحضّر إنجازك',
                message: 'لحظات ونعرض لك خلاصة تحديك.',
              ),
            ),
            ChallengeError(:final message) => _statusScaffold(
              ChallengeStatusView(
                icon: Icons.cloud_off_rounded,
                title: 'تعذّر تحميل إنجازك',
                message: message,
                actionLabel: 'حاول مرة أخرى',
                onAction: () => context.read<ChallengeCubit>().retry(),
              ),
            ),
            ChallengeCompleted(:final data) => _completed(data),
            ChallengeNotStarted() ||
            ChallengeInProgress() => const FeaturePageShell(
              currentDestination: null,
              child: SizedBox.shrink(),
            ),
          };
        },
      ),
    );
  }

  Widget _statusScaffold(Widget child) {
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
                const ChallengeCompactHeader(
                  title: 'إنجازك',
                  subtitle: 'تحدي ٣٠ يوم',
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _completed(ChallengeData data) {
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
                const ChallengeCompactHeader(
                  title: 'إنجازك',
                  subtitle: 'تحدي ٣٠ يوم',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
                    children: [
                      const Center(child: _CompletionBadge()),
                      const SizedBox(height: 28),
                      Text(
                        'ما شاء الله، أتممت رحلة الثلاثين يومًا',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: challengeText(context),
                          fontSize: 24,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'ثلاثون يومًا من الثبات، خطوة بعد خطوة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: challengeSecondaryText(context),
                          fontSize: 14,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w500,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _StatsCard(
                        completedDays: data.fullyCompletedDays,
                        totalTasks: data.totalTasksDone,
                        longestStreak: data.longestFullStreak,
                      ),
                      const SizedBox(height: 22),
                      const _DuaCard(),
                      const SizedBox(height: 28),
                      ChallengePrimaryButton(
                        label: 'العودة للرئيسية',
                        onPressed: () => context.go(AppRoutes.home),
                      ),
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

class _CompletionBadge extends StatelessWidget {
  const _CompletionBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);

    return Semantics(
      container: true,
      label: 'شارة إتمام ثلاثين يومًا',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutBack,
          builder: (context, value, child) => Transform.scale(
            scale: value,
            child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
          ),
          child: Container(
            width: 150,
            height: 150,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: challengeRaisedSurface(context),
              border: Border.all(color: scheme.secondary, width: 3),
              boxShadow: [
                BoxShadow(
                  color: scheme.secondary.withValues(
                    alpha: isDark ? 0.18 : 0.12,
                  ),
                  blurRadius: 18,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '٣٠',
                  style: TextStyle(
                    fontSize: 64,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w800,
                    color: challengeAccent(context),
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.completedDays,
    required this.totalTasks,
    required this.longestStreak,
  });

  final int completedDays;
  final int totalTasks;
  final int longestStreak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          _StatRow(
            icon: Icons.event_available_rounded,
            label: 'أيام مكتملة',
            value: challengeDaysLabel(completedDays),
          ),
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
          _StatRow(
            icon: Icons.task_alt_rounded,
            label: 'مهام منجزة',
            value: challengeTasksLabel(totalTasks),
          ),
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
          _StatRow(
            icon: Icons.local_fire_department_rounded,
            label: 'أطول سلسلة',
            value: challengeDaysLabel(longestStreak),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: challengeAccent(context), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: challengeSecondaryText(context),
                fontSize: 13,
                fontFamily: 'IBMPlexSansArabic',
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: challengeText(context),
              fontSize: 15,
              fontFamily: 'IBMPlexSansArabic',
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.secondary.withValues(alpha: isDark ? 0.10 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.secondary.withValues(alpha: isDark ? 0.28 : 0.34),
        ),
      ),
      child: Text(
        'تقبّل الله منك وثبّتك',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: challengeAccent(context),
          fontSize: 16,
          fontFamily: 'IBMPlexSansArabic',
          fontWeight: FontWeight.w700,
          height: 1.6,
        ),
      ),
    );
  }
}
