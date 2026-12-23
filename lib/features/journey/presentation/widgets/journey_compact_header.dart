import 'package:flutter/material.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/navigation/app_back_navigation.dart';

/// Compact, calm header for Journey screens.
/// Keeps teal/gold Islamic identity without a large hero block.
class JourneyCompactHeader extends StatelessWidget {
  const JourneyCompactHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.onBackPressed,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: isDark
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.72)
            : scheme.surface.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? scheme.onSurface.withValues(alpha: 0.08)
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showBackButton)
            _HeaderIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'رجوع',
              onTap: onBackPressed ?? () => appBack(context),
            )
          else
            const SizedBox(width: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Opacity(
                      opacity: 0.75,
                      child: Image.asset(
                        AppAssets.logoEmblem,
                        width: 18,
                        height: 18,
                        color: isDark ? AppColors.sand : null,
                        colorBlendMode: isDark ? BlendMode.srcIn : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 20,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: 0.68),
                      fontSize: 12.5,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ] else
            const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: isDark
          ? scheme.onSurface.withValues(alpha: 0.06)
          : scheme.primary.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Icon(
              icon,
              size: 18,
              color: isDark ? AppColors.sand : scheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}
