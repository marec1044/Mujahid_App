import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_cubit.dart';
import '../state/journey_state.dart';
import '../utils/journey_arabic_date.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_cubit_scope.dart';
import '../widgets/journey_status_view.dart';

class JourneyProgressHistoryPage extends StatelessWidget {
  const JourneyProgressHistoryPage({
    super.key,
    this.uid,
    this.repository,
    this.clock,
  });

  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;

  @override
  Widget build(BuildContext context) {
    return JourneyCubitScope(
      uid: uid,
      repository: repository,
      clock: clock,
      builder: (context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: JourneyBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const JourneyCompactHeader(
                  title: 'كل تقدمي',
                  subtitle: 'سجل أيامك في رحلتك',
                  showBackButton: true,
                ),
                Expanded(
                  child: BlocBuilder<JourneyCubit, JourneyState>(
                    builder: (context, state) => switch (state) {
                      JourneyLoading() => const JourneyStatusView(
                        loading: true,
                        icon: Icons.hourglass_empty_rounded,
                        title: 'نحضّر سجلك',
                        message: 'لحظات وتظهر أيام رحلتك هنا.',
                      ),
                      JourneyError(:final message) => JourneyStatusView(
                        icon: Icons.cloud_off_rounded,
                        title: 'تعذّر عرض سجلك',
                        message: message,
                        actionLabel: 'حاول مرة أخرى',
                        onAction: () => context.read<JourneyCubit>().retry(),
                      ),
                      JourneyNoActive() => JourneyStatusView(
                        icon: Icons.explore_outlined,
                        title: 'لا يوجد تقدم مسجل بعد.',
                        message:
                            'ابدأ رحلتك بخطوة واضحة، وسيظهر هنا سجل أيامك.',
                        actionLabel: 'اختر معركتك الأولى',
                        onAction: () => context.push(AppRoutes.battleSelection),
                      ),
                      JourneyReady(:final data) => _HistoryList(
                        days: data.days,
                      ),
                    },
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

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.days});

  final List<JourneyDayEntry> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const JourneyStatusView(
        icon: Icons.hourglass_empty_rounded,
        title: 'لا يوجد تقدم مسجل بعد.',
        message: 'سيظهر هنا سجل أيامك بعد أول يوم في رحلتك.',
      );
    }

    // Newest first, so today is always at the top regardless of source order.
    final ordered = List<JourneyDayEntry>.of(days)
      ..sort((a, b) => b.dayNumber.compareTo(a.dayNumber));

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      itemCount: ordered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _HistoryRow(day: ordered[index]),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.day});

  final JourneyDayEntry day;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (label, color, bg, icon) = switch (day.state) {
      JourneyDayState.completed => (
        'مكتمل',
        AppColors.success,
        AppColors.success.withValues(alpha: isDark ? 0.18 : 0.12),
        Icons.check_rounded,
      ),
      JourneyDayState.missed => (
        // Calm neutral wording and colour; no blame, no alarm styling.
        'لم يكتمل',
        scheme.onSurface.withValues(alpha: 0.62),
        isDark
            ? AppColors.white.withValues(alpha: 0.08)
            : AppColors.border.withValues(alpha: 0.35),
        Icons.remove_rounded,
      ),
      JourneyDayState.pending => (
        'بانتظار تسجيلك',
        isDark ? AppColors.gold : const Color(0xFF8A6A00),
        AppColors.gold.withValues(alpha: isDark ? 0.16 : 0.14),
        Icons.more_horiz_rounded,
      ),
      JourneyDayState.future => (
        'قادم',
        scheme.onSurface.withValues(alpha: 0.62),
        isDark
            ? AppColors.white.withValues(alpha: 0.08)
            : AppColors.border.withValues(alpha: 0.35),
        Icons.schedule_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.cardTeal.withValues(alpha: 0.72)
            : AppColors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? AppColors.white.withValues(alpha: 0.08)
              : AppColors.border.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.gold.withValues(alpha: 0.10)
                  : AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              '${day.dayNumber}',
              style: TextStyle(
                color: isDark ? AppColors.gold : AppColors.primary,
                fontSize: 14,
                fontFamily: 'IBMPlexSansArabic',
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اليوم ${day.dayNumber}',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14.5,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  journeyArabicDate(day.date),
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.68),
                    fontSize: 12,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11.5,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
