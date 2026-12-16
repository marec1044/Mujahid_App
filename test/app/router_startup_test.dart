import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/app/router/app_router.dart';

void main() {
  testWidgets('router constructs before Firebase is initialized', (
    tester,
  ) async {
    expect(appRouter, isNotNull);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
