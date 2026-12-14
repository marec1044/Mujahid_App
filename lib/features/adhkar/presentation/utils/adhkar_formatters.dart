import '../../../../shared/utils/arabic_digits.dart';

export '../../../../shared/utils/arabic_digits.dart';

String repeatLabel(int count) {
  if (count == 1) return 'مرة واحدة';
  if (count == 2) return 'مرتان';
  if (count >= 3 && count <= 10) return '${arabicDigits(count)} مرات';
  return '${arabicDigits(count)} مرة';
}

String durationLabel(int minutes) {
  if (minutes <= 0) return 'أقل من دقيقة';
  if (minutes == 1) return 'نحو دقيقة';
  if (minutes == 2) return 'نحو دقيقتين';
  if (minutes <= 10) return 'نحو ${arabicDigits(minutes)} دقائق';
  return 'نحو ${arabicDigits(minutes)} دقيقة';
}

String completedDhikrLabel(int completed, int total) {
  if (completed <= 0) return 'لم يكتمل أي ذكر بعد';
  if (completed == 1) return 'اكتمل ذكر واحد من ${arabicDigits(total)}';
  if (completed == 2) return 'اكتمل ذكران من ${arabicDigits(total)}';
  if (completed >= total) return 'اكتملت جميع الأذكار';
  return 'اكتملت ${arabicDigits(completed)} أذكار من ${arabicDigits(total)}';
}

String sessionStats(int dhikrCount, int repeats, int minutes) =>
    '${arabicDigits(dhikrCount)} أذكار مختارة • '
    '${arabicDigits(repeats)} تكرارات • ${durationLabel(minutes)}';

String minutesUnit(int minutes) => minutes == 1 ? 'دقيقة' : 'دقائق';
