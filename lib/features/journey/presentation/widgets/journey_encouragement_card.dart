import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

const _darkSurface = Color(0xFF1E2828);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);
const _darkTealAccent = Color(0xFF7FC2BA);
const _lightGoldInk = Color(0xFF8A6A00);

enum JourneyMessageType { encouragement, relapse }

class JourneyEncouragementCard extends StatelessWidget {
  const JourneyEncouragementCard({
    super.key,
    this.type = JourneyMessageType.encouragement,
    this.onContinue,
  });

  final JourneyMessageType type;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final isRelapse = type == JourneyMessageType.relapse;
    final accent = isRelapse
        ? (isDark ? AppColors.gold : _lightGoldInk)
        : (isDark ? _darkTealAccent : AppColors.primary);
    final borderColor = isRelapse
        ? AppColors.gold.withValues(alpha: isDark ? 0.30 : 0.38)
        : (isDark ? _darkBorder : AppColors.primary.withValues(alpha: 0.22));

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isRelapse
            ? (isDark ? _darkSurface : AppColors.sand.withValues(alpha: 0.30))
            : (isDark
                  ? _darkSurface
                  : AppColors.primary.withValues(alpha: 0.10)),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.30)
                : (isRelapse
                      ? AppColors.gold.withValues(alpha: 0.12)
                      : AppColors.primary.withValues(alpha: 0.10)),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: 16,
            bottom: 16,
            child: Container(
              width: 4,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.30 : 0.24),
                        ),
                      ),
                      child: Icon(
                        isRelapse
                            ? Icons.wb_twilight_rounded
                            : Icons.auto_awesome_rounded,
                        color: accent,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isRelapse) ...[
                            Text(
                              'لطيف مع نفسك، ثابت في طريقك',
                              style: TextStyle(
                                color: isDark ? _darkText : scheme.onSurface,
                                fontSize: 16,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w700,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'وقعت النهارده؟ ولا يهمك... ارجع وكمل.',
                              style: TextStyle(
                                color: isDark
                                    ? _darkSecondaryText
                                    : scheme.onSurface.withValues(alpha: 0.68),
                                fontSize: 13,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w500,
                                height: 1.6,
                              ),
                            ),
                          ] else ...[
                            Text(
                              'رسالة لك اليوم',
                              style: TextStyle(
                                color: isDark
                                    ? _darkSecondaryText
                                    : scheme.onSurface.withValues(alpha: 0.68),
                                fontSize: 11.5,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'استمر، كل خطوة لها أثر',
                              style: TextStyle(
                                color: isDark ? _darkText : scheme.onSurface,
                                fontSize: 16,
                                fontFamily: 'IBMPlexSansArabic',
                                fontWeight: FontWeight.w700,
                                height: 1.6,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (isRelapse) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: onContinue,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? _darkTealAccent
                            : AppColors.primary,
                        foregroundColor: isDark
                            ? const Color(0xFF0B1010)
                            : AppColors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'أكمل رحلتي',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
