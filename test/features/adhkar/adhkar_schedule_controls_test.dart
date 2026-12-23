import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'package:mujahid/features/adhkar/presentation/widgets/adhkar_schedule_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('enabling morning and evening requests blocked permission', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = AdhkarScheduleStore.test();
    await store.load();
    store.setNotificationsAllowed(false);
    var requests = 0;
    store.onScheduleChanged = (request) async {
      if (request) {
        requests++;
        store.setNotificationsAllowed(true);
      }
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdhkarScheduleControls(store: store),
          ),
        ),
      ),
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
  });

  testWidgets('salawat settings are edited in a dialog and saved together', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = AdhkarScheduleStore.test();
    await store.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdhkarScheduleControls(store: store),
          ),
        ),
      ),
    );

    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), '45');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(store.salawatIntervalMinutes, 45);
    expect(store.salawatEnabled, isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
