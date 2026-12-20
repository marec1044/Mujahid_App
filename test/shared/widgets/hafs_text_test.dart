import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/shared/widgets/hafs_text.dart';

void main() {
  testWidgets('keeps Hafs for letters and the UI font for punctuation', (
    tester,
  ) async {
    const data = 'حَدَّثَنَا مُحَمَّدٌ، أَخْبَرَنَا';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: HafsText(data, style: TextStyle(fontSize: 16))),
      ),
    );

    // The plain text is preserved, so text finders keep working.
    final textFinder = find.text(data);
    expect(textFinder, findsOneWidget);

    final textWidget = tester.widget<Text>(textFinder);
    expect(textWidget.style?.fontFamily, 'KFGQPCUthmanicHafs');

    final rootSpan = textWidget.textSpan! as TextSpan;
    final spans = rootSpan.children!.cast<TextSpan>();
    final commaSpan = spans.firstWhere((span) => span.text == '،');
    expect(commaSpan.style?.fontFamily, 'IBMPlexSansArabic');

    final letterSpan = spans.firstWhere((span) => span.text!.contains('حَ'));
    expect(letterSpan.style, isNull, reason: 'letters inherit the Hafs style');
  });
}
