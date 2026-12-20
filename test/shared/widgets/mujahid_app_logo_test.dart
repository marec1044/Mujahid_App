import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/app/app_assets.dart';
import 'package:mujahid/shared/widgets/mujahid_app_logo.dart';

void main() {
  testWidgets('MujahidAppLogo shows the app icon asset and Mujahid label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MujahidAppLogo(size: 120))),
    );
    await tester.pumpAndSettle();

    final images = find.byType(Image);
    expect(images, findsOneWidget);

    final imageWidget = tester.widget<Image>(images.first);
    final image = imageWidget.image;
    expect(image, isNotNull);
    expect((image as dynamic).assetName, AppAssets.appIcon);

    expect(find.text('Mujahid'), findsOneWidget);
  });

  testWidgets('MujahidAppLogo can render icon only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MujahidAppLogo(size: 96, showWordmark: false)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Mujahid'), findsNothing);
  });
}
