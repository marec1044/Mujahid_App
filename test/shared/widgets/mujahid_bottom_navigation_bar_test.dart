import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/shared/widgets/mujahid_bottom_navigation_bar.dart';

void main() {
  Future<void> pumpBar(
    WidgetTester tester, {
    MujahidDestination? current,
    ValueChanged<MujahidDestination>? onSelected,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: MujahidBottomNavigationBar(
            currentDestination: current,
            onDestinationSelected: onSelected ?? (_) {},
          ),
        ),
      ),
    );
  }

  testWidgets('shows every destination label', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBar(tester);

    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('الصلاة'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.bySemanticsLabel('القرآن الكريم'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('reports the tapped destination', (tester) async {
    MujahidDestination? selected;
    await pumpBar(tester, onSelected: (value) => selected = value);

    await tester.tap(find.text('الإعدادات'));
    await tester.pump();

    expect(selected, MujahidDestination.settings);
  });

  testWidgets('uses the selected icon for the current destination', (
    tester,
  ) async {
    await pumpBar(tester, current: MujahidDestination.home);

    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsNothing);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });
}
