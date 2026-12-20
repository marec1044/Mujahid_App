import 'package:flutter/material.dart';

import '../../app/app_assets.dart';
import '../../app/theme/app_colors.dart';

/// The app's launcher mark clipped to the rounded-square app icon shape,
/// optionally followed by the "Mujahid" wordmark.
class MujahidAppLogo extends StatelessWidget {
  const MujahidAppLogo({
    super.key,
    this.size = 112,
    this.showWordmark = true,
    this.wordmarkColor = AppColors.primary,
    this.semanticLabel = 'شعار تطبيق مُجاهد',
  });

  final double size;
  final bool showWordmark;
  final Color wordmarkColor;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.235),
      child: Image.asset(
        AppAssets.appIcon,
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: semanticLabel,
      ),
    );

    if (!showWordmark) return mark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: size * 0.10),
        Text(
          'Mujahid',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: wordmarkColor,
            fontSize: size * 0.16,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
