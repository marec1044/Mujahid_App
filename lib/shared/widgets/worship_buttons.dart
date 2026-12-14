import 'package:flutter/material.dart';

import '../theme/worship_palette.dart';

class WorshipPrimaryButton extends StatelessWidget {
  const WorshipPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: palette.button,
          foregroundColor: palette.onButton,
          disabledBackgroundColor: palette.button.withValues(alpha: 0.4),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

class WorshipOutlineButton extends StatelessWidget {
  const WorshipOutlineButton({
    super.key,
    required this.label,
    this.icon,
    this.iconWidget,
    this.iconAtStart = false,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final bool iconAtStart;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.heading,
          side: BorderSide(color: palette.strongBorder.withValues(alpha: 0.75)),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconAtStart && iconWidget != null) ...[
              iconWidget!,
              const SizedBox(width: 6),
            ],
            if (iconAtStart && icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (!iconAtStart && icon != null) ...[
              const SizedBox(width: 6),
              Icon(icon, size: 18),
            ],
            if (!iconAtStart && iconWidget != null) ...[
              const SizedBox(width: 6),
              iconWidget!,
            ],
          ],
        ),
      ),
    );
  }
}
