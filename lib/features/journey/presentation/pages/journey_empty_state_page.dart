import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../journey_mock_data.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';

class JourneyEmptyStatePage extends StatefulWidget {
  const JourneyEmptyStatePage({super.key});

  @override
  State<JourneyEmptyStatePage> createState() => _JourneyEmptyStatePageState();
}

class _JourneyEmptyStatePageState extends State<JourneyEmptyStatePage> {
  bool _redirectScheduled = false;

  void _scheduleRedirectToHome() {
    if (_redirectScheduled) return;
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.go(AppRoutes.journeyHome, extra: journeyMockStartedBattle);
    });
  }

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final isCurrent = route?.isCurrent ?? true;
    if (journeyMockHasStarted) {
      // Never show the first-time empty state once a journey has started this
      // session, even while the route is animating out.
      if (isCurrent) _scheduleRedirectToHome();
      // Avoid flashing the empty state while the redirect is pending.
      return const FeaturePageShell(
        currentDestination: null,
        child: SizedBox.shrink(),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return FeaturePageShell(
      currentDestination: null,
      child: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const JourneyCompactHeader(
                title: 'جاهد نفسك',
                subtitle: 'ابدأ رحلتك بخطوة واضحة',
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.gold.withValues(alpha: 0.10)
                                  : AppColors.primary.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? AppColors.gold.withValues(alpha: 0.18)
                                    : AppColors.primary.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Icon(
                              Icons.explore_outlined,
                              color: isDark
                                  ? AppColors.gold
                                  : AppColors.primary,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            'لم تبدأ رحلتك بعد',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 28,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'اختر المعركة التي تريد أن تبدأ بها، وخطوة بخطوة سنمشي معك نحو نسخة أقرب إلى ما تحب.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurface.withValues(alpha: 0.68),
                              fontSize: 14.5,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                              height: 1.8,
                            ),
                          ),
                          const SizedBox(height: 32),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: () =>
                                  context.push(AppRoutes.battleSelection),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'اختر معركتك الأولى',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
