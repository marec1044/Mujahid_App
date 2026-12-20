import 'package:flutter/material.dart';

import '../../app/theme/mujahid_fonts.dart';

/// Characters that Hafs draws as Quranic marks instead of punctuation.
///
/// The Hafs font is a Quranic script: it draws the Arabic comma and semicolon
/// as rosette markers (the same shape as an ayah end), so these characters are
/// rendered with the app's UI font instead.
const _uiFontCharacters = {'\u060C', '\u061B'};

/// Splits [text] into spans: Arabic text keeps [style] (the Hafs font) while
/// punctuation Hafs would draw as Quranic marks uses the UI font.
List<InlineSpan> hafsSpans(String text, TextStyle style) {
  final spans = <InlineSpan>[];
  final buffer = StringBuffer();
  bool? currentIsUiFont;

  void flush() {
    if (buffer.isEmpty) return;
    spans.add(
      TextSpan(
        text: buffer.toString(),
        style: currentIsUiFont!
            ? style.copyWith(fontFamily: MujahidFonts.hafsFallback.first)
            : null,
      ),
    );
    buffer.clear();
  }

  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final isUiFont = _uiFontCharacters.contains(char);
    if (currentIsUiFont != null && isUiFont != currentIsUiFont) flush();
    currentIsUiFont = isUiFont;
    buffer.write(char);
  }
  flush();
  return spans;
}

/// Displays Arabic worship text with the Hafs font.
///
/// Letters keep Hafs, while punctuation Hafs draws as Quranic marks (e.g. the
/// Arabic comma) uses the app's UI font. The plain text is unchanged.
class HafsText extends StatelessWidget {
  const HafsText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.maxLines,
    this.overflow,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final baseStyle = MujahidFonts.applyHafs(style);
    return Text.rich(
      TextSpan(children: hafsSpans(data, baseStyle)),
      style: baseStyle,
      textAlign: textAlign ?? TextAlign.start,
      textDirection: textDirection,
      maxLines: maxLines,
      overflow: overflow ?? TextOverflow.clip,
    );
  }
}
