import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/app/theme/app_colors.dart';
import 'package:mujahid/app/theme/theme_factory.dart';
import 'package:mujahid/shared/widgets/app_page_chrome.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';

void main() {
  test('page background matches home in both themes', () {
    expect(
      ThemeFactory.build(Brightness.light).scaffoldBackgroundColor,
      const Color(0xFFFAFBF9),
    );
    expect(
      ThemeFactory.build(Brightness.dark).scaffoldBackgroundColor,
      AppColors.darkBackground,
    );
  });

  for (final dark in [false, true]) {
    testWidgets(
      'shared back controls use RTL and the shared background, dark=$dark',
      (tester) async {
        final theme = ThemeFactory.build(
          dark ? Brightness.dark : Brightness.light,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: WorshipBackground(
                  child: Column(
                    children: [
                      AppTopBar(title: 'عنوان', onBack: () {}),
                      WorshipTopBar(title: 'عنوان', onBack: () {}),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final backButtons = find.byTooltip('رجوع');
        expect(backButtons, findsNWidgets(2));
        for (final element in tester.elementList(backButtons)) {
          final backIcon = find.descendant(
            of: find.byWidget(element.widget),
            matching: find.byIcon(Icons.arrow_back_rounded),
          );
          expect(
            Directionality.of(tester.element(backIcon)),
            TextDirection.rtl,
          );
          expect(
            tester.getCenter(backIcon).dx,
            greaterThan(
              tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
            ),
          );
        }
        final background = tester.widget<ColoredBox>(
          find
              .descendant(
                of: find.byType(WorshipBackground),
                matching: find.byType(ColoredBox),
              )
              .first,
        );
        expect(background.color, theme.scaffoldBackgroundColor);
      },
    );
  }
}
