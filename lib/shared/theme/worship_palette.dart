import 'package:flutter/material.dart';

/// Warm cream/sand palette shared by the worship screens (adhkar, misbaha)
/// in both themes.
class WorshipPalette {
  const WorshipPalette._({
    required this.background,
    required this.backgroundTop,
    required this.card,
    required this.border,
    required this.strongBorder,
    required this.heading,
    required this.body,
    required this.muted,
    required this.gold,
    required this.goldSoft,
    required this.iconBackground,
    required this.track,
    required this.button,
    required this.onButton,
    required this.shadow,
  });

  factory WorshipPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const WorshipPalette._(
        background: Color(0xFF102626),
        backgroundTop: Color(0xFF153130),
        card: Color(0xFF163A3A),
        border: Color(0xFF2A504D),
        strongBorder: Color(0xFF4E7268),
        heading: Color(0xFFF4EBD9),
        body: Color(0xFFD9D3C5),
        muted: Color(0xFF9DB5B0),
        gold: Color(0xFFE4C179),
        goldSoft: Color(0xFFC9A961),
        iconBackground: Color(0xFF1C4744),
        track: Color(0xFF234846),
        button: Color(0xFF2D6B65),
        onButton: Color(0xFFFFFFFF),
        shadow: Color(0x33000000),
      );
    }
    return const WorshipPalette._(
      background: Color(0xFFFAF5E9),
      backgroundTop: Color(0xFFFDFAF2),
      card: Color(0xFFFFFDF9),
      border: Color(0xFFF0E3C8),
      strongBorder: Color(0xFFD8C398),
      heading: Color(0xFF0B4B4A),
      body: Color(0xFF4E5D58),
      muted: Color(0xFF95998E),
      gold: Color(0xFFC6A05B),
      goldSoft: Color(0xFFE7D4AC),
      iconBackground: Color(0xFFFAF1DD),
      track: Color(0xFFECE2CD),
      button: Color(0xFF0B4B4A),
      onButton: Color(0xFFFFFFFF),
      shadow: Color(0x0F0B4B4A),
    );
  }

  final Color background;
  final Color backgroundTop;
  final Color card;
  final Color border;
  final Color strongBorder;
  final Color heading;
  final Color body;
  final Color muted;
  final Color gold;
  final Color goldSoft;
  final Color iconBackground;
  final Color track;
  final Color button;
  final Color onButton;
  final Color shadow;
}
