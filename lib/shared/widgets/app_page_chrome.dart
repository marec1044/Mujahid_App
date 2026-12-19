import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Theme-aligned colors shared by feature pages that follow the app identity.
///
/// Derived from the app [ThemeData] so pages match the same teal, pearl and
/// card language as the rest of Mujahid in both light and dark modes.
class AppPageColors {
  const AppPageColors._({
    required this.background,
    required this.card,
    required this.border,
    required this.heading,
    required this.body,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.track,
    required this.gold,
  });

  factory AppPageColors.of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return AppPageColors._(
      background: theme.scaffoldBackgroundColor,
      card: theme.cardTheme.color ?? scheme.surface,
      border: scheme.outlineVariant,
      heading: scheme.onSurface,
      body: scheme.onSurface.withValues(alpha: .82),
      muted: scheme.onSurfaceVariant,
      accent: scheme.primary,
      accentSoft: isDark
          ? AppColors.darkElevated
          : AppColors.primary.withValues(alpha: .08),
      onAccent: scheme.onPrimary,
      track: isDark ? AppColors.darkBorder : AppColors.coolLightGray,
      gold: scheme.secondary,
    );
  }

  final Color background;
  final Color card;
  final Color border;
  final Color heading;
  final Color body;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color track;
  final Color gold;
}

/// Flat, theme-coloured page shell.
class AppPageScaffold extends StatelessWidget {
  const AppPageScaffold({
    super.key,
    required this.child,
    this.bottomNavigationBar,
  });

  final Widget child;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(
        bottom: bottomNavigationBar == null,
        child: child,
      ),
    );
  }
}

/// Compact header that matches the app's top bars.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.onClose,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (onBack != null)
            PositionedDirectional(
              start: 4,
              child: IconButton(
                onPressed: onBack,
                tooltip: 'رجوع',
                icon: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 28,
                    color: colors.heading,
                  ),
                ),
              ),
            ),
          if (trailing != null)
            PositionedDirectional(end: 6, child: trailing!)
          else if (onClose != null)
            PositionedDirectional(
              end: 4,
              child: IconButton(
                onPressed: onClose,
                tooltip: 'إغلاق',
                icon: Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: colors.muted,
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: trailing != null ? 140 : 52,
            ),
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.heading,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded, flat card used across feature pages.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.onTap,
    this.color,
    this.borderColor,
    this.borderWidth = 1,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    final content = Padding(padding: padding, child: child);
    return Material(
      color: color ?? colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: borderColor ?? colors.border,
          width: borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Primary action button that matches the app's filled buttons.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 54,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final style = FilledButton.styleFrom(
      backgroundColor: colors.accent,
      foregroundColor: colors.onAccent,
      disabledBackgroundColor: colors.accent.withValues(alpha: .38),
      disabledForegroundColor: colors.onAccent.withValues(alpha: .8),
      elevation: 0,
      minimumSize: Size.fromHeight(height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: theme.textTheme.titleSmall?.copyWith(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
      ),
    );

    return SizedBox(
      width: double.infinity,
      height: height,
      child: icon == null
          ? FilledButton(
              onPressed: onPressed,
              style: style,
              child: Text(label),
            )
          : FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: Icon(icon, size: 20),
              label: Text(label),
            ),
    );
  }
}

/// Secondary outlined action button that matches the app's outlined buttons.
class AppOutlineButton extends StatelessWidget {
  const AppOutlineButton({
    super.key,
    required this.label,
    this.icon,
    this.iconWidget,
    this.iconAtEnd = false,
    this.onPressed,
    this.height = 48,
  });

  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final bool iconAtEnd;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final leading = iconWidget ?? (icon == null ? null : Icon(icon, size: 18));
    final widget = leading == null
        ? Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!iconAtEnd) ...[leading, const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (iconAtEnd) ...[const SizedBox(width: 6), leading],
            ],
          );

    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.heading,
          side: BorderSide(color: colors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: theme.textTheme.labelLarge?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: widget,
      ),
    );
  }
}

/// Soft rounded tile that holds a feature icon.
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    this.size = 52,
    this.radius = 16,
    this.iconSize,
  });

  final IconData icon;
  final double size;
  final double radius;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colors.border.withValues(alpha: .7)),
      ),
      child: Icon(
        icon,
        color: colors.accent,
        size: iconSize ?? size * .48,
      ),
    );
  }
}
