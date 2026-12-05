import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../challenge_mock_data.dart';
import '../challenge_navigation.dart';
import '../challenge_plural.dart';
import '../challenge_widgets.dart';

class ChallengeCompletePage extends StatefulWidget {
  const ChallengeCompletePage({super.key});

  @override
  State<ChallengeCompletePage> createState() => _ChallengeCompletePageState();
}

class _ChallengeCompletePageState extends State<ChallengeCompletePage> {
  @override
  void initState() {
    super.initState();
    ensureChallengeMockInitialized();
    if (!challengeMockHasStarted) {
      scheduleChallengeRedirect(context, AppRoutes.challenge);
    } else if (!challengeMockIsComplete) {
      scheduleChallengeRedirect(context, AppRoutes.challengeDaily);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!challengeMockHasStarted || !challengeMockIsComplete) {
      return const FeaturePageShell(
        currentDestination: null,
        child: SizedBox.shrink(),
      );
    }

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
                          fontFamily: 'Cairo',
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
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w500,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _StatsCard(
                        completedDays: challengeMockFullyCompletedDays,
                        totalTasks: challengeMockTotalTasksDone,
                        longestStreak: challengeMockLongestFullStreak,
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
                    fontFamily: 'Cairo',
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
                fontFamily: 'Cairo',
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
              fontFamily: 'Cairo',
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
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          height: 1.6,
        ),
      ),
    );
  }
}
