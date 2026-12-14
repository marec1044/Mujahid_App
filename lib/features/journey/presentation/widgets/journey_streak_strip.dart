import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_state.dart';
import '../utils/journey_arabic_date.dart';

// Dark-only palette, mirrored from Journey Home. Light Mode is unchanged.
const _darkSurface = Color(0xFF171F1F);
const _darkSurfaceRaised = Color(0xFF1E2828);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);
const _darkMutedText = Color(0xFF8B9B96);
const _darkAction = Color(0xFF7FC2BA);

class JourneyStreakStrip extends StatelessWidget {
  const JourneyStreakStrip({super.key, required this.data});

  final JourneyData data;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final streak = data.currentStreak;
    final completedDays = data.totalCompletedDays;
    final todayMissed = data.todayState == JourneyDayState.missed;
    final window = _buildStreakDays(data.days);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? _darkSurface : scheme.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? _darkBorder
              : scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.32)
                : AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? _darkSurfaceRaised
                      : AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: isDark ? AppColors.gold : const Color(0xFF8A6A00),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _completedDaysLabel(completedDays),
                      style: TextStyle(
                        color: isDark ? _darkText : scheme.onSurface,
                        fontSize: 18,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      todayMissed
                          ? 'سلسلتك القادمة تبدأ غدًا'
                          : _streakLabel(streak),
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
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              // Cap the dot size so tablets do not blow the circles up to the
              // full width of their Row slot; phones keep the full slot width.
              const gap = 8.0;
              const maxDotSize = 38.0;
              final count = window.isEmpty ? 1 : window.length;
              final slot = (constraints.maxWidth - gap * (count - 1)) / count;
              final dotSize = slot > maxDotSize ? maxDotSize : slot;
              return Center(
                child: Directionality(
                  // Deliberate RTL order: oldest day on the right, today on
                  // the left.
                  textDirection: TextDirection.rtl,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < window.length; i++) ...[
                        SizedBox(
                          width: dotSize,
                          child: _DayDot(
                            key: ValueKey(
                              'journey-streak-day-${window[i].dayNumber}',
                            ),
                            day: window[i],
                          ),
                        ),
                        if (i != window.length - 1) const SizedBox(width: gap),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _LegendDot(color: AppColors.success, label: 'مكتمل'),
              _LegendDot(
                color: isDark
                    ? _darkMutedText.withValues(alpha: 0.55)
                    : const Color(0xFFD9DDE0),
                label: 'لم يكتمل',
              ),
              _LegendDot(
                color: Colors.transparent,
                label: 'بانتظار تسجيلك',
                dashed: true,
                dashedColor: isDark
                    ? AppColors.gold.withValues(alpha: 0.65)
                    : AppColors.gold,
              ),
              _LegendDot(
                color: Colors.transparent,
                label: 'قادم',
                dashed: true,
                dashedColor: isDark
                    ? _darkMutedText.withValues(alpha: 0.55)
                    : scheme.onSurface.withValues(alpha: 0.28),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push(AppRoutes.journeyProgressHistory),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? _darkAction : AppColors.primary,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'عرض كل التقدم',
                    style: TextStyle(
                      fontSize: 13,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _completedDaysLabel(int days) {
  if (days == 0) return '0 يوم من الالتزام';
  if (days == 1) return 'يوم واحد من الالتزام';
  if (days == 2) return 'يومان من الالتزام';
  if (days <= 10) return '$days أيام من الالتزام';
  return '$days يومًا من الالتزام';
}

String _streakLabel(int streak) {
  if (streak == 1) return 'سلسلة حالية: يوم واحد';
  if (streak == 2) return 'سلسلة حالية: يومان';
  if (streak <= 10) return 'سلسلة حالية: $streak أيام';
  return 'سلسلة حالية: $streak يومًا';
}

List<_StreakDay> _buildStreakDays(List<JourneyDayEntry> days) {
  // Oldest first; the Row is rendered RTL so the oldest sits on the right.
  final start = days.length <= 7 ? 0 : days.length - 7;
  final window = days.sublist(start);
  return [
    for (var index = 0; index < window.length; index++)
      _StreakDay(
        dayNumber: window[index].dayNumber,
        label: journeyArabicWeekdayShort(window[index].date),
        status: window[index].state,
        isToday: index == window.length - 1,
      ),
  ];
}

class _StreakDay {
  const _StreakDay({
    required this.dayNumber,
    required this.label,
    required this.status,
    this.isToday = false,
  });

  final int dayNumber;
  final String label;
  final JourneyDayState status;
  final bool isToday;
}

class _DayDot extends StatelessWidget {
  const _DayDot({super.key, required this.day});

  final _StreakDay day;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final dashed =
        day.status == JourneyDayState.future ||
        day.status == JourneyDayState.pending;
    final (fill, border) = switch (day.status) {
      JourneyDayState.completed => (
        isDark ? _darkSurfaceRaised : AppColors.success.withValues(alpha: 0.18),
        isDark
            ? AppColors.success.withValues(alpha: 0.45)
            : AppColors.success.withValues(alpha: 0.55),
      ),
      JourneyDayState.missed => (
        // Calm neutral treatment; never red/alarming.
        isDark ? _darkSurface : scheme.outlineVariant.withValues(alpha: 0.35),
        isDark
            ? _darkBorder.withValues(alpha: 0.9)
            : scheme.outline.withValues(alpha: 0.9),
      ),
      JourneyDayState.pending => (
        isDark
            ? AppColors.gold.withValues(alpha: 0.18)
            : AppColors.gold.withValues(alpha: 0.20),
        isDark
            ? AppColors.gold.withValues(alpha: 0.65)
            : AppColors.gold.withValues(alpha: 0.85),
      ),
      JourneyDayState.future => (
        Colors.transparent,
        isDark
            ? _darkMutedText.withValues(alpha: 0.55)
            : scheme.onSurface.withValues(alpha: 0.28),
      ),
    };

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            painter: dashed ? _DashedCirclePainter(color: border) : null,
            child: Container(
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: dashed ? null : Border.all(color: border, width: 1.2),
              ),
              alignment: Alignment.center,
              child: day.status == JourneyDayState.completed
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.success.withValues(alpha: 0.95),
                    )
                  : day.status == JourneyDayState.pending
                  ? Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.95),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          day.isToday ? 'اليوم' : day.label,
          style: TextStyle(
            color: isDark
                ? _darkSecondaryText
                : scheme.onSurface.withValues(alpha: 0.68),
            fontSize: 11,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.dashed = false,
    this.dashedColor,
  });

  final Color color;
  final String label;
  final bool dashed;
  final Color? dashedColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 10,
          height: 10,
          child: CustomPaint(
            painter: dashed
                ? _DashedCirclePainter(
                    color:
                        dashedColor ?? scheme.onSurface.withValues(alpha: 0.28),
                    strokeWidth: 1.2,
                  )
                : null,
            child: dashed
                ? null
                : DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: isDark
                ? _darkSecondaryText
                : scheme.onSurface.withValues(alpha: 0.68),
            fontSize: 11,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter({required this.color, this.strokeWidth = 1.4});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    const dashCount = 10;
    const total = 3.141592653589793 * 2;
    const dash = total / (dashCount * 2);
    for (var i = 0; i < dashCount; i++) {
      final start = i * dash * 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start - 1.5707963267948966,
        dash,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
