import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/day_completion_state.dart';
import '../../domain/entities/daily_progress.dart';

class StreakStrip extends StatelessWidget {
  const StreakStrip({
    super.key,
    required this.history,
    required this.startDate,
    required this.currentStreak,
  });

  final List<DailyProgress> history;
  final DateTime startDate;
  final int currentStreak;

  DailyProgress? _progressForDate(List<DailyProgress> h, DateTime d) {
    try {
      return h.firstWhere((p) =>
          p.date.year == d.year &&
          p.date.month == d.month &&
          p.date.day == d.day);
    } catch (_) {
      return null;
    }
  }

  bool _isValidDay(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    return !day.isBefore(start) && !day.isAfter(today);
  }

  Color _dayColor(DailyProgress? p, DateTime day) {
    if (!_isValidDay(day)) {
      return AppColors.border.withValues(alpha: 0.2);
    }
    if (p == null) {
      return AppColors.border.withValues(alpha: 0.3);
    }
    switch (p.state) {
      case DayCompletionState.completed:
        return AppColors.success;
      case DayCompletionState.partial:
        return AppColors.warning;
      case DayCompletionState.missed:
        return AppColors.error.withValues(alpha: 0.6);
    }
  }

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    return diff.toString();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final days = List.generate(7, (i) {
      return DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: 6 - i));
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.local_fire_department,
              color: AppColors.warning,
              size: 24,
            ),
            const SizedBox(width: 8),
            Text(
              '$currentStreak أيام متتالية',
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 20,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days.map((day) {
              final progress = _progressForDate(history, day);
              final color = _dayColor(progress, day);
              final hasProgress = progress != null;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: hasProgress ? color : AppColors.border.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: !hasProgress || !_isValidDay(day)
                          ? Border.all(
                              color: AppColors.border.withValues(alpha: 0.3),
                            )
                          : null,
                    ),
                    child: progress != null &&
                            progress.state == DayCompletionState.completed
                        ? const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 16,
                          )
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _dayLabel(day),
                    style: TextStyle(
                      color: hasProgress && _isValidDay(day)
                          ? AppColors.darkText
                          : AppColors.border.withValues(alpha: 0.6),
                      fontSize: 10,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => context.go(AppRoutes.journeyProgressHistory),
          child: const Text(
            'عرض كل التقدم',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 14,
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }
}
