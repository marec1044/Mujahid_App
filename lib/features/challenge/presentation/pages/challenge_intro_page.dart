import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../challenge_mock_data.dart';
import '../challenge_widgets.dart';

class ChallengeIntroPage extends StatefulWidget {
  const ChallengeIntroPage({super.key});

  @override
  State<ChallengeIntroPage> createState() => _ChallengeIntroPageState();
}

class _ChallengeIntroPageState extends State<ChallengeIntroPage> {
  @override
  void initState() {
    super.initState();
    ensureChallengeMockInitialized();
  }

  Future<void> _openChallenge(String route) async {
    await context.push(route);
    if (!mounted) return;
    setState(() {});
  }

  void _startChallenge() {
    startChallengeMock();
    _openChallenge(AppRoutes.challengeDaily);
  }

  @override
  Widget build(BuildContext context) {
    final started = challengeMockHasStarted;
    final complete = challengeMockIsComplete;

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
                  title: 'تحدي ٣٠ يوم',
                  subtitle: 'ثلاثون يومًا من الثبات',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                    children: [
                      if (!started)
                        ..._notStarted()
                      else if (!complete)
                        ..._inProgress()
                      else
                        ..._completed(),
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

  List<Widget> _notStarted() => [
    const _IntroHeroCard(),
    const SizedBox(height: 26),
    const ChallengeSectionHeader(
      title: 'كيف يعمل التحدي',
      caption: 'ثلاث خطوات واضحة',
    ),
    const SizedBox(height: 14),
    const _HowItWorksList(),
    const SizedBox(height: 26),
    const ChallengeSectionHeader(
      title: 'مهامك اليومية',
      caption: 'خمس مهام ثابتة كل يوم. علّمها في صفحة اليوم.',
    ),
    const SizedBox(height: 14),
    const ChallengeTaskPreviewList(titles: kChallengeTasks),
    const SizedBox(height: 22),
    ChallengePrimaryButton(label: 'ابدأ التحدي', onPressed: _startChallenge),
  ];

  List<Widget> _inProgress() => [
    _ContinueCard(
      day: challengeMockCurrentDay,
      totalDone: challengeMockTotalTasksDone,
      percent: challengeMockOverallPercent,
      progress: challengeMockOverallProgress,
      onContinue: () => _openChallenge(AppRoutes.challengeDaily),
    ),
  ];

  List<Widget> _completed() => [
    _CompletedCard(
      onViewAchievement: () => _openChallenge(AppRoutes.challengeComplete),
    ),
  ];
}

class _IntroHeroCard extends StatelessWidget {
  const _IntroHeroCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.secondary.withValues(alpha: 0.30),
                  ),
                ),
                child: Icon(
                  Icons.flag_rounded,
                  color: challengeAccent(context),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'تحدي ٣٠ يومًا',
                  style: TextStyle(
                    color: challengeText(context),
                    fontSize: 20,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'ثلاثون يومًا، وخمس مهام ثابتة كل يوم. خذها خطوة بخطوة، بلا سرعة وبلا ضغط؛ فقط ثباتك أنت.',
            style: TextStyle(
              color: challengeSecondaryText(context),
              fontSize: 13.5,
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w500,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(label: '٣٠ يومًا'),
              _InfoChip(label: '٥ مهام يوميًا'),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.secondary.withValues(
          alpha: challengeIsDark(context) ? 0.12 : 0.08,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: challengeAccent(context),
          fontSize: 11.5,
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }
}

class _HowItWorksList extends StatelessWidget {
  const _HowItWorksList();

  static const List<String> _steps = [
    'علّم ما أنجزته كل يوم.',
    'لو لم تُكمل يومًا، لا يتوقف التحدي؛ تكمّل من اليوم التالي.',
    'المنافسة مع نفسك فقط، لا مع أحد غيرك.',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      toArabicDigits(i + 1),
                      style: TextStyle(
                        color: challengeAccent(context),
                        fontSize: 11.5,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _steps[i],
                      style: TextStyle(
                        color: challengeSecondaryText(context),
                        fontSize: 13.5,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w500,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.day,
    required this.totalDone,
    required this.percent,
    required this.progress,
    required this.onContinue,
  });

  final int day;
  final int totalDone;
  final int percent;
  final double progress;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اليوم ${toArabicDigits(day)} من ٣٠',
                      style: TextStyle(
                        color: challengeText(context),
                        fontSize: 19,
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
                    const SizedBox(height: 10),
                    Text(
                      'تقدمك الكلي',
                      style: TextStyle(
                        color: challengeSecondaryText(context),
                        fontSize: 12.5,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${toArabicDigits(totalDone)} من ${toArabicDigits(kChallengeTotalTaskSlots)} مهمة',
                      style: TextStyle(
                        color: challengeSecondaryText(context),
                        fontSize: 12.5,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              ChallengeProgressRing(
                progress: progress,
                label: '${toArabicDigits(percent)}٪',
                caption:
                    '${toArabicDigits(totalDone)}/${toArabicDigits(kChallengeTotalTaskSlots)}',
                semanticsLabel: 'نسبة إنجاز التحدي',
              ),
            ],
          ),
          const SizedBox(height: 18),
          ChallengePrimaryButton(label: 'أكمل التحدي', onPressed: onContinue),
        ],
      ),
    );
  }
}

class _CompletedCard extends StatelessWidget {
  const _CompletedCard({required this.onViewAchievement});

  final VoidCallback onViewAchievement;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.secondary.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: challengeAccent(context),
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'أتممت رحلة الثلاثين يومًا. تقبّل الله منك.',
                  style: TextStyle(
                    color: challengeText(context),
                    fontSize: 16,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ChallengePrimaryButton(
            label: 'عرض إنجازك',
            onPressed: onViewAchievement,
          ),
        ],
      ),
    );
  }
}
