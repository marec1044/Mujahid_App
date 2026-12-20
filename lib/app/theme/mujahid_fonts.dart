import 'package:flutter/material.dart';

/// Bundled font families used for worship content.
abstract final class MujahidFonts {
  /// KFGQPC Hafs Uthmanic Script, used for Quran, adhkar, and hadith text.
  static const hafs = 'KFGQPCUthmanicHafs';

  /// The Hafs font only contains Quranic Arabic glyphs; punctuation and any
  /// missing symbols fall back to the app's Arabic UI font.
  static const hafsFallback = <String>['IBMPlexSansArabic'];

  /// Returns [base] with the Hafs font and its fallback applied.
  static TextStyle applyHafs(TextStyle? base) {
    return (base ?? const TextStyle()).copyWith(
      fontFamily: hafs,
      fontFamilyFallback: hafsFallback,
    );
  }
}
