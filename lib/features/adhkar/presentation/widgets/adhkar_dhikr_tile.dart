import 'package:flutter/material.dart';

import '../../domain/entities/dhikr.dart';
import '../utils/adhkar_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../../../../shared/widgets/hafs_text.dart';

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
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final completed = isCompleted || count >= dhikr.targetCount;
    final inProgress = count > 0 && !completed;
    final highlighted = isCurrent && !completed;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      borderColor: highlighted
          ? colors.accent.withValues(alpha: .5)
          : colors.border,
      borderWidth: highlighted ? 1.2 : 1,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HafsText(
                  normalizeUthmaniSukun(dhikr.title),
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFamily: 'QuranUthmani',
                    fontSize: 16,
                    height: 2,
                    fontWeight: FontWeight.w400,
                    color: colors.heading,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  repeatLabel(dhikr.targetCount),
                  textAlign: TextAlign.start,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    height: 1.5,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _statusLabel(completed, inProgress),
                  textAlign: TextAlign.start,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    height: 1.5,
                    fontWeight: completed || inProgress
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: completed || inProgress
                        ? colors.accent
                        : colors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 34,
            child: _statusIcon(colors, completed, inProgress),
          ),
        ],
      ),
    );
  }

  Widget _statusIcon(AppPageColors colors, bool completed, bool inProgress) {
    if (completed) {
      return Icon(Icons.check_rounded, size: 24, color: colors.accent);
    }
    if (inProgress) {
      return Center(
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.accentSoft,
            border: Border.all(color: colors.accent.withValues(alpha: .35)),
          ),
          child: Icon(Icons.play_arrow_rounded, size: 18, color: colors.accent),
        ),
      );
    }
    return Icon(
      Icons.menu_book_outlined,
      size: 22,
      color: colors.muted.withValues(alpha: .7),
    );
  }

  String _statusLabel(bool completed, bool inProgress) {
    if (completed) return 'تمت القراءة';
    if (inProgress) {
      return '${repeatLabel(count)} من ${arabicDigits(dhikr.targetCount)} '
          '• قيد القراءة';
    }
    return 'لم يبدأ';
  }
}
