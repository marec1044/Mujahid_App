import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/app/app_assets.dart';
import 'package:mujahid/shared/widgets/mujahid_app_logo.dart';

void main() {
  testWidgets('MujahidAppLogo shows the transparent SVG mark and label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MujahidAppLogo(size: 120))),
    );
    await tester.pumpAndSettle();

    final svgFinder = find.byType(SvgPicture);
    expect(svgFinder, findsOneWidget);

    final svgWidget = tester.widget<SvgPicture>(svgFinder);
    final loader = svgWidget.bytesLoader as SvgAssetLoader;
    expect(loader.assetName, AppAssets.logoRiver);

    expect(find.text('Mujahid'), findsOneWidget);
  });

  testWidgets('MujahidAppLogo can render the mark only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MujahidAppLogo(size: 96, showWordmark: false)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.text('Mujahid'), findsNothing);
  });
}
