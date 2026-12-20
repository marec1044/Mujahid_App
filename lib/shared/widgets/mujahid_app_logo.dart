import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/app_assets.dart';
import '../../app/theme/app_colors.dart';

/// The transparent Mujahid emblem, optionally followed by the "Mujahid"
/// wordmark.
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
    final mark = SvgPicture.asset(
      AppAssets.logoRiver,
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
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
