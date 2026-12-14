import 'package:flutter/material.dart';

import '../../domain/entities/dhikr.dart';
import '../utils/adhkar_formatters.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';

class AdhkarDhikrTile extends StatelessWidget {
  const AdhkarDhikrTile({
    super.key,
    required this.dhikr,
    required this.count,
    required this.onTap,
    this.isCurrent = false,
    this.isCompleted = false,
  });

  final Dhikr dhikr;
  final int count;
  final VoidCallback onTap;
  final bool isCurrent;

  /// Keeps the check mark visible for a persisted completion (24h window).
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final completed = isCompleted || count >= dhikr.targetCount;
    final inProgress = count > 0 && !completed;
    final borderColor = isCurrent && !completed
        ? palette.gold.withValues(alpha: 0.55)
        : palette.border;

    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dhikr.title,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16.5,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: palette.heading,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${repeatLabel(dhikr.targetCount)} • '
                      '${durationLabel(dhikr.estimatedMinutes)}',
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        height: 1.5,
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _statusLabel(completed, inProgress),
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        height: 1.5,
                        fontWeight: completed || inProgress
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: completed
                            ? palette.heading
                            : inProgress
                            ? palette.gold
                            : palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 32,
                child: _statusIcon(palette, completed, inProgress),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusIcon(WorshipPalette palette, bool completed, bool inProgress) {
    if (completed) {
      return Icon(Icons.check_rounded, size: 25, color: palette.heading);
    }
    if (inProgress) {
      return Center(
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: palette.heading.withValues(alpha: 0.45)),
          ),
          child: Icon(
            Icons.play_arrow_rounded,
            size: 16,
            color: palette.heading,
          ),
        ),
      );
    }
    return Icon(
      Icons.menu_book_outlined,
      size: 23,
      color: palette.gold.withValues(alpha: 0.8),
    );
  }

  String _statusLabel(bool completed, bool inProgress) {
    if (completed) return 'تمت القراءة • يتجدد بعد ٢٤ ساعة';
    if (inProgress) {
      return '${repeatLabel(count)} من ${arabicDigits(dhikr.targetCount)} '
          '• قيد القراءة';
    }
    return 'لم يبدأ';
  }
}
