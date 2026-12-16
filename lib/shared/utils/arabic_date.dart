import 'arabic_digits.dart';

const _weekdays = <String>[
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const _months = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// A friendly Arabic label for [date]: "اليوم", "أمس" or the full date.
String arabicDateLabel(DateTime date) {
  final now = DateTime.now();
  final day = DateTime(date.year, date.month, date.day);
  final today = DateTime(now.year, now.month, now.day);
  final difference = today.difference(day).inDays;

  if (difference == 0) return 'اليوم';
  if (difference == 1) return 'أمس';

  return '${_weekdays[date.weekday - 1]} '
      '${arabicDigits(date.day)} ${_months[date.month - 1]} '
      '${arabicDigits(date.year)}';
}

/// A short Arabic clock label such as "٠٩:٠٥ ص".
String arabicTimeLabel(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = arabicDigits(date.minute).padLeft(2, '٠');
  return '${arabicDigits(hour)}:$minute ${date.hour < 12 ? 'ص' : 'م'}';
}
