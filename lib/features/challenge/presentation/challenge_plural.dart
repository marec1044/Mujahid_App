import 'challenge_mock_data.dart' show toArabicDigits;

/// Arabic day-count forms, matching Journey's grammar:
/// ٠ يوم / يوم واحد / يومان / ٣–١٠ أيام / ١١+ يومًا.
///
/// Digits are Arabic-Indic, consistent with the rest of Challenge.
String challengeDaysLabel(int days) {
  if (days <= 0) return '٠ يوم';
  if (days == 1) return 'يوم واحد';
  if (days == 2) return 'يومان';
  final value = toArabicDigits(days);
  if (days <= 10) return '$value أيام';
  return '$value يومًا';
}

/// Arabic task-count forms, matching Journey's grammar:
/// ٠ مهمة / مهمة واحدة / مهمتان / ٣–١٠ مهام / ١١+ مهمة.
///
/// Digits are Arabic-Indic, consistent with the rest of Challenge.
String challengeTasksLabel(int tasks) {
  if (tasks <= 0) return '٠ مهمة';
  if (tasks == 1) return 'مهمة واحدة';
  if (tasks == 2) return 'مهمتان';
  final value = toArabicDigits(tasks);
  if (tasks <= 10) return '$value مهام';
  return '$value مهمة';
}
