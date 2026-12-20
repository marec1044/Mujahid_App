import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/shared/utils/arabic_text_formatters.dart';

void main() {
  test('Hafs display fixes rounded zeros without dropping waqf or letters', () {
    const source = 'أُو\u06DFلَٰٓئِكَ عَلَىٰ هُدًى \u06D6 وَأُو\u06DFلَٰٓئِكَ';
    const expected =
        'أُو\u0652لَٰٓئِكَ عَلَىٰ هُدًى \u06D6 وَأُو\u0652لَٰٓئِكَ';

    final displayed = normalizeUthmaniSukun(source);

    expect(displayed, expected);
    expect(displayed.runes.length, source.runes.length);
    expect(displayed, contains('\u06D6'));
  });
}
