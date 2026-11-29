import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../journey_mock_data.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';

class JourneyProgressHistoryPage extends StatelessWidget {
  const JourneyProgressHistoryPage({super.key, this.days = journeyMockHistory});

  /// Injectable for testing the supported empty/partial states. Production
  /// navigation always uses the shared static mock history.
  final List<JourneyMockDay> days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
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
                child: days.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'لا يوجد تقدم مسجل بعد.',
                            style: TextStyle(
                              color: scheme.onSurface.withValues(alpha: 0.68),
                              fontSize: 14,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                        itemCount: days.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return _HistoryRow(day: days[index]);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.day});

  final JourneyMockDay day;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (label, color, bg, icon) = switch (day.status) {
      JourneyDayStatus.completed => (
        'مكتمل',
        AppColors.success,
        AppColors.success.withValues(alpha: isDark ? 0.18 : 0.12),
        Icons.check_rounded,
      ),
      JourneyDayStatus.partial => (
        'جزئي',
        isDark ? AppColors.warning : const Color(0xFFB7791F),
        AppColors.warning.withValues(alpha: isDark ? 0.18 : 0.16),
        Icons.remove_rounded,
      ),
      JourneyDayStatus.missed => (
        'فاتك',
        scheme.onSurface.withValues(alpha: 0.62),
        isDark
            ? AppColors.white.withValues(alpha: 0.08)
            : AppColors.border.withValues(alpha: 0.35),
        Icons.close_rounded,
      ),
      JourneyDayStatus.future => (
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
              '${day.day}',
              style: TextStyle(
                color: isDark ? AppColors.gold : AppColors.primary,
                fontSize: 14,
                fontFamily: 'Cairo',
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
                  'اليوم ${day.day}',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14.5,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  day.date,
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.68),
                    fontSize: 12,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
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
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.completed}/${day.total}',
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.68),
                  fontSize: 11.5,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w600,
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
