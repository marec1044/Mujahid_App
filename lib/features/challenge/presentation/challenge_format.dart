/// The five tasks shown on every day of the challenge, in display order.
///
/// The order matches `ChallengeTask.values`, so UI indexes can map directly.
const List<String> kChallengeTasks = [
  'الصلاة',
  'ورد القرآن',
  'أذكار',
  'عمل صالح',
  'مجاهدة شخصية',
];

/// Arabic-Indic digits used consistently across the Challenge UI.
String toArabicDigits(Object value) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final buffer = StringBuffer();
  for (final rune in value.toString().runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(digits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}
