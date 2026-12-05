import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class ThemeFactory {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark
        ? const ColorScheme.dark(
            primary: AppColors.primaryDark,
            onPrimary: AppColors.white,
            secondary: AppColors.gold,
            onSecondary: AppColors.darkText,
            secondaryContainer: AppColors.darkElevated,
            onSecondaryContainer: AppColors.darkOnSurface,
            tertiary: AppColors.cardTeal,
            onTertiary: AppColors.white,
            surface: AppColors.darkBackground,
            onSurface: AppColors.darkOnSurface,
            onSurfaceVariant: AppColors.secondaryText,
            error: AppColors.dangerDark,
            onError: AppColors.darkBackground,
            surfaceContainerHighest: AppColors.darkElevated,
            outline: AppColors.darkBorder,
            outlineVariant: AppColors.darkBorder,
          )
        : const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.white,
            secondary: AppColors.gold,
            onSecondary: AppColors.darkText,
            secondaryContainer: AppColors.pearlWhite,
            onSecondaryContainer: AppColors.primary,
            tertiary: AppColors.cardTeal,
            onTertiary: AppColors.white,
            surface: AppColors.white,
            onSurface: AppColors.darkText,
            onSurfaceVariant: AppColors.mutedText,
            error: AppColors.danger,
            onError: AppColors.white,
            surfaceContainerHighest: AppColors.white,
            outline: AppColors.coolLightGray,
            outlineVariant: AppColors.coolLightGray,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      fontFamily: 'IBMPlexSansArabic',
      iconTheme: IconThemeData(color: scheme.primary),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark
            ? AppColors.darkBackground
            : AppColors.lightBackground,
        foregroundColor: scheme.onSurface,
        iconTheme: IconThemeData(color: scheme.primary),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.cardTeal : AppColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .8)),
        ),
      ),
      dividerColor: scheme.outlineVariant,
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: .55),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: scheme.primary),
      ),
    );
  }
}
