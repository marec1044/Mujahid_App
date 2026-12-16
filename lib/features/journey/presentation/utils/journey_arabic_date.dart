const _arabicMonths = [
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

/// Short weekday labels, indexed by `DateTime.weekday % 7`.
const _arabicWeekdays = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

String journeyArabicDate(DateTime date) {
  final month = _arabicMonths[date.month - 1];
  return '${date.day} $month ${date.year}';
}

String journeyArabicWeekdayShort(DateTime date) =>
    _arabicWeekdays[date.weekday % 7];
