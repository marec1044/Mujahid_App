import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/challenge/presentation/challenge_plural.dart';

void main() {
  test('day counts use the Journey plural forms with Arabic-Indic digits', () {
    expect(challengeDaysLabel(0), '٠ يوم');
    expect(challengeDaysLabel(1), 'يوم واحد');
    expect(challengeDaysLabel(2), 'يومان');
    expect(challengeDaysLabel(3), '٣ أيام');
    expect(challengeDaysLabel(10), '١٠ أيام');
    expect(challengeDaysLabel(11), '١١ يومًا');
    expect(challengeDaysLabel(30), '٣٠ يومًا');
  });

  test('task counts use the Journey plural forms with Arabic-Indic digits', () {
    expect(challengeTasksLabel(0), '٠ مهمة');
    expect(challengeTasksLabel(1), 'مهمة واحدة');
    expect(challengeTasksLabel(2), 'مهمتان');
    expect(challengeTasksLabel(3), '٣ مهام');
    expect(challengeTasksLabel(10), '١٠ مهام');
    expect(challengeTasksLabel(11), '١١ مهمة');
    expect(challengeTasksLabel(30), '٣٠ مهمة');
  });

  test('day labels never use the incorrect tanween spelling', () {
    for (final days in [0, 1, 2, 3, 10, 11, 30]) {
      expect(challengeDaysLabel(days), isNot(contains('يوماً')));
    }
  });
}
