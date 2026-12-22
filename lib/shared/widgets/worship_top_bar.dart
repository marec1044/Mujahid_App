import 'package:flutter/material.dart';

import '../theme/worship_palette.dart';

class WorshipTopBar extends StatelessWidget {
  const WorshipTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.onClose,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  /// Optional control pinned to the opposite side of the back button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (onBack != null)
            Positioned(
              left: 6,
              child: IconButton(
                onPressed: onBack,
                tooltip: 'رجوع',
                icon: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 24,
                    color: palette.heading,
                  ),
                ),
              ),
            ),
          if (trailing != null)
            Positioned(right: 6, child: trailing!)
          else if (onClose != null)
            Positioned(
              right: 6,
              child: IconButton(
                onPressed: onClose,
                tooltip: 'إغلاق',
                icon: Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: palette.heading,
                ),
              ),
            ),
          Padding(
            // Reserve the trailing control group so a wide segmented control
            // cannot sit underneath the centered title on narrow phones.
            padding: EdgeInsets.symmetric(
              horizontal:
                  trailing != null && MediaQuery.sizeOf(context).width >= 380
                  ? 150
                  : 56,
            ),
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.heading,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
