import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/navigation/app_back_navigation.dart';

class JourneyHeader extends StatelessWidget {
  const JourneyHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.dayNumber,
    this.showBackButton = false,
    this.onBackPressed,
  });

  final String title;
  final String? subtitle;
  final int? dayNumber;
  final bool showBackButton;
  final VoidCallback? onBackPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 38, 22, 30),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.primary, Color(0xFF0D5A59)],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Decorative background motif
          Positioned(
            top: -28,
            right: -24,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.075,
                child: Icon(
                  Icons.mosque_outlined,
                  size: 180,
                  color: AppColors.white,
                ),
              ),
            ),
          ),

          Positioned(
            bottom: -20,
            left: -18,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.055,
                child: Icon(
                  Icons.auto_awesome,
                  size: 90,
                  color: AppColors.gold,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (showBackButton) ...[
                  Material(
                    color: AppColors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: onBackPressed ?? () => appBack(context),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.white,
                            size: 17,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 23,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            color: AppColors.white.withValues(alpha: 0.75),
                            fontSize: 12.5,
                            fontFamily: 'IBMPlexSansArabic',
                            fontWeight: FontWeight.w500,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (dayNumber != null) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: AppColors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$dayNumber',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 20,
                            height: 1.2,
                            fontFamily: 'IBMPlexSansArabic',
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'اليوم',
                          style: TextStyle(
                            color: AppColors.white.withValues(alpha: 0.85),
                            fontSize: 10,
                            fontFamily: 'IBMPlexSansArabic',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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
