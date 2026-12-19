import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'package:mujahid/features/adhkar/presentation/widgets/adhkar_schedule_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('two switches update immediately and reveal frequency and times', (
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
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    expect(find.text('وقت أذكار الصباح'), findsOneWidget);
    expect(find.text('وقت أذكار المساء'), findsOneWidget);
    expect(find.text('كثافة الإشعارات'), findsNothing);
    await tester.tap(find.text('إشعارات الأذكار العامة'));
    await tester.pumpAndSettle();
    expect(store.generalEnabled, isTrue);
    expect(find.text('كثافة الإشعارات'), findsOneWidget);
    expect(
      find.text(
        'الإشعارات تشتغل أثناء النهار وتتوقف تلقائيًا في وضع الهدوء من ١١ مساءً حتى ٧ صباحًا.',
      ),
      findsOneWidget,
    );
    await store.setEnabled(false);
    await tester.pumpAndSettle();
    expect(find.text('وقت أذكار الصباح'), findsNothing);
    expect(find.text('وقت أذكار المساء'), findsNothing);
    expect(store.morningTime, '06:30');
  });
}
