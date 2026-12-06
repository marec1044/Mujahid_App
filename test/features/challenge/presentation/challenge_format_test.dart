import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/presentation/challenge_format.dart';

void main() {
  test('Arabic-Indic digits are used consistently', () {
    expect(toArabicDigits(0), '٠');
    expect(toArabicDigits(7), '٧');
    expect(toArabicDigits(30), '٣٠');
    expect(toArabicDigits(150), '١٥٠');
    expect(toArabicDigits('١٠٠٪'), '١٠٠٪');
  });

  test('the five task labels stay in the domain enum order', () {
    expect(kChallengeTasks, [
      'الصلاة',
      'ورد القرآن',
      'أذكار',
      'عمل صالح',
      'مجاهدة شخصية',
    ]);
  });
}
