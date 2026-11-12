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

String _arabicDigits(String value) => value.replaceAllMapped(
  RegExp(r'\d'),
  (match) => String.fromCharCode(0x0660 + int.parse(match[0]!)),
);

String formatAssistantArabicTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'ص' : 'م';
  return '${_arabicDigits(hour.toString())}:${_arabicDigits(minute)} $period';
}

String formatAssistantArabicDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final date =
      '${_arabicDigits(local.day.toString())} ${_arabicMonths[local.month - 1]} ${_arabicDigits(local.year.toString())}';
  return '$date • ${formatAssistantArabicTime(local)}';
}
