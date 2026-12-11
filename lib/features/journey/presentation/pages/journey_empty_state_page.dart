import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_cubit.dart';
import '../state/journey_state.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_cubit_scope.dart';
import '../widgets/journey_status_view.dart';

class JourneyEmptyStatePage extends StatefulWidget {
  const JourneyEmptyStatePage({
    super.key,
    this.uid,
    this.repository,
    this.clock,
  });

  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;

  @override
  State<JourneyEmptyStatePage> createState() => _JourneyEmptyStatePageState();
}

class _JourneyEmptyStatePageState extends State<JourneyEmptyStatePage> {
  bool _redirectScheduled = false;

  void _scheduleRedirectToHome(BuildContext context) {
    if (_redirectScheduled) return;
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(AppRoutes.journeyHome);
    });
  }

  @override
  Widget build(BuildContext context) {
    return JourneyCubitScope(
      uid: widget.uid,
      repository: widget.repository,
      clock: widget.clock,
      builder: (context) => FeaturePageShell(
        currentDestination: null,
        child: JourneyBackground(
          child: SafeArea(
            bottom: false,
            child: BlocBuilder<JourneyCubit, JourneyState>(
              builder: (context, state) {
                if (state is JourneyReady) {
                  // The user already has an active journey; the empty state is
                  // never shown again.
                  _scheduleRedirectToHome(context);
                  return const SizedBox.shrink();
                }

                return Column(
                  children: [
                    const JourneyCompactHeader(
                      title: 'جاهد نفسك',
                      subtitle: 'ابدأ رحلتك بخطوة واضحة',
                    ),
                    Expanded(
                      child: switch (state) {
                        JourneyLoading() => const JourneyStatusView(
                          loading: true,
                          icon: Icons.hourglass_empty_rounded,
                          title: 'نحضّر رحلتك',
                          message: 'لحظات ونعرض لك حالة رحلتك.',
                        ),
                        JourneyError(:final message) => JourneyStatusView(
                          icon: Icons.cloud_off_rounded,
                          title: 'تعذّر تحميل رحلتك',
                          message: message,
                          actionLabel: 'حاول مرة أخرى',
                          onAction: () => context.read<JourneyCubit>().retry(),
                        ),
                        JourneyNoActive() => JourneyStatusView(
                          icon: Icons.explore_outlined,
                          title: 'لم تبدأ رحلتك بعد',
                          message:
                              'اختر المعركة التي تريد أن تبدأ بها، وخطوة بخطوة سنمشي معك نحو نسخة أقرب إلى ما تحب.',
                          actionLabel: 'اختر معركتك الأولى',
                          onAction: () =>
                              context.push(AppRoutes.battleSelection),
                        ),
                        JourneyReady() => const SizedBox.shrink(),
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
