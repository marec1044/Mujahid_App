import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class ThemeFactory {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark
        ? const ColorScheme.dark(
            primary: AppColors.primary,
            onPrimary: AppColors.white,
            secondary: AppColors.gold,
            onSecondary: AppColors.darkText,
            secondaryContainer: AppColors.sand,
            onSecondaryContainer: AppColors.darkText,
            tertiary: AppColors.cardTeal,
            onTertiary: AppColors.white,
            surface: AppColors.darkBackground,
            onSurface: AppColors.lightBackground,
            surfaceContainerHighest: AppColors.cardTeal,
            outline: AppColors.secondaryText,
            outlineVariant: AppColors.cardTeal,
          )
        : const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.white,
            secondary: AppColors.gold,
            onSecondary: AppColors.darkText,
            secondaryContainer: AppColors.sand,
            onSecondaryContainer: AppColors.darkText,
            tertiary: AppColors.cardTeal,
            onTertiary: AppColors.white,
            surface: AppColors.white,
            onSurface: AppColors.darkText,
            surfaceContainerHighest: AppColors.lightBackground,
            outline: AppColors.border,
            outlineVariant: AppColors.border,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      fontFamily: 'IBMPlexSansArabic',
      appBarTheme: AppBarTheme(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.cardTeal : AppColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .45)),
        ),
      ),
      dividerColor: scheme.outlineVariant.withValues(alpha: .5),
    );
  }
}
