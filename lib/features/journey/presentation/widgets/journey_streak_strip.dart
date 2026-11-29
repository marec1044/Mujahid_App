import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../journey_mock_data.dart';

// Dark-only palette, mirrored from Journey Home. Light Mode is unchanged.
const _darkSurface = Color(0xFF171F1F);
const _darkSurfaceRaised = Color(0xFF1E2828);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);
const _darkMutedText = Color(0xFF8B9B96);
const _darkAction = Color(0xFF7FC2BA);

class JourneyStreakStrip extends StatelessWidget {
  const JourneyStreakStrip({super.key});

  // Both the streak count and the seven dots come from the same mock history
  // used by Progress History, so the two screens cannot disagree.
  static final List<_StreakDay> _days = _buildStreakDays();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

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
                      '$journeyMockCurrentStreak أيام متتالية',
                      style: TextStyle(
                        color: isDark ? _darkText : scheme.onSurface,
                        fontSize: 18,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      'ثباتك في آخر 7 أيام',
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
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (var i = 0; i < _days.length; i++) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _DayDot(day: _days[i]),
                  ),
                ),
                if (i != _days.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _LegendDot(color: AppColors.success, label: 'مكتمل'),
              _LegendDot(color: AppColors.warning, label: 'جزئي'),
              _LegendDot(
                color: isDark
                    ? _darkMutedText.withValues(alpha: 0.55)
                    : const Color(0xFFD9DDE0),
                label: 'فاتك',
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
                      fontFamily: 'Cairo',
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

List<_StreakDay> _buildStreakDays() {
  // Oldest to newest, matching the weekday labels used by the mock data.
  final window = journeyMockHistory
      .take(journeyMockWeekdayLabels.length)
      .toList()
      .reversed
      .toList();
  return [
    for (var i = 0; i < window.length; i++)
      _StreakDay(label: journeyMockWeekdayLabels[i], status: window[i].status),
  ];
}

class _StreakDay {
  const _StreakDay({required this.label, required this.status});

  final String label;
  final JourneyDayStatus status;
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.day});

  final _StreakDay day;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (fill, border) = switch (day.status) {
      JourneyDayStatus.completed => (
        isDark ? _darkSurfaceRaised : AppColors.success.withValues(alpha: 0.18),
        isDark
            ? AppColors.success.withValues(alpha: 0.45)
            : AppColors.success.withValues(alpha: 0.55),
      ),
      JourneyDayStatus.partial => (
        isDark ? _darkSurfaceRaised : AppColors.warning.withValues(alpha: 0.20),
        isDark
            ? AppColors.warning.withValues(alpha: 0.42)
            : AppColors.warning.withValues(alpha: 0.65),
      ),
      JourneyDayStatus.missed => (
        isDark ? _darkSurface : scheme.outlineVariant.withValues(alpha: 0.35),
        isDark
            ? _darkBorder.withValues(alpha: 0.9)
            : scheme.outline.withValues(alpha: 0.9),
      ),
      JourneyDayStatus.future => (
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
            painter: day.status == JourneyDayStatus.future
                ? _DashedCirclePainter(color: border)
                : null,
            child: Container(
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: day.status == JourneyDayStatus.future
                    ? null
                    : Border.all(color: border, width: 1.2),
              ),
              alignment: Alignment.center,
              child: day.status == JourneyDayStatus.completed
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.success.withValues(alpha: 0.95),
                    )
                  : day.status == JourneyDayStatus.partial
                  ? Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.95),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          day.label,
          style: TextStyle(
            color: isDark
                ? _darkSecondaryText
                : scheme.onSurface.withValues(alpha: 0.68),
            fontSize: 11,
            fontFamily: 'Cairo',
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
            fontFamily: 'Cairo',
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
