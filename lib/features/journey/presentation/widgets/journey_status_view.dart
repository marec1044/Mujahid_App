import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// Calm, shared presentation for loading, error, and empty Journey states.
class JourneyStatusView extends StatelessWidget {
  const JourneyStatusView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.gold.withValues(alpha: 0.10)
                      : AppColors.primary.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark
                        ? AppColors.gold.withValues(alpha: 0.18)
                        : AppColors.primary.withValues(alpha: 0.08),
                  ),
                ),
                child: loading
                    ? const Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Icon(
                        icon,
                        color: isDark ? AppColors.gold : AppColors.primary,
                        size: 40,
                      ),
              ),
              const SizedBox(height: 26),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 24,
                  fontFamily: 'IBMPlexSansArabic',
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.68),
                  fontSize: 14,
                  fontFamily: 'IBMPlexSansArabic',
                  fontWeight: FontWeight.w500,
                  height: 1.8,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: onAction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      actionLabel!,
                      style: const TextStyle(
                        fontSize: 15,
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
      ),
    );
  }
}
