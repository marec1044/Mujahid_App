import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final store = AdhkarCompletionStore.instance;
  final reference = DateTime(2026, 11, 14, 9);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a completed dhikr stays checked for 24 hours then resets', () async {
    await store.load(now: reference);
    store.markCompleted('morning-istighfar', at: reference);

    expect(store.isCompleted('morning-istighfar', now: reference), isTrue);
    expect(
      store.isCompleted(
        'morning-istighfar',
        now: reference.add(const Duration(hours: 23, minutes: 59)),
      ),
      isTrue,
    );
    expect(
      store.isCompleted(
        'morning-istighfar',
        now: reference.add(const Duration(hours: 24)),
      ),
      isFalse,
    );
  });

  test('load restores only completions inside the 24 hour window', () async {
    SharedPreferences.setMockInitialValues({
      'adhkar_completed_at_v1': jsonEncode({
        'still-valid': reference.millisecondsSinceEpoch,
        'expired': reference
            .subtract(const Duration(hours: 25))
            .millisecondsSinceEpoch,
      }),
    });

    await store.load(now: reference);

    expect(store.isCompleted('still-valid', now: reference), isTrue);
    expect(store.isCompleted('expired', now: reference), isFalse);
  });

  test('purgeExpired reports when a check mark should be removed', () async {
    await store.load(now: reference);
    store.markCompleted(
      'old',
      at: reference.subtract(const Duration(hours: 25)),
    );
    store.markCompleted('fresh', at: reference);

    expect(store.purgeExpired(now: reference), isTrue);
    expect(store.isCompleted('old', now: reference), isFalse);
    expect(store.isCompleted('fresh', now: reference), isTrue);
    expect(store.purgeExpired(now: reference), isFalse);
  });

  test('an expired completion clears the active session count', () async {
    final categories = await loadAdhkarCategories();
    final morning = categories.firstWhere(
      (category) => category.id == 'morning',
    );
    final dhikrId = morning.dhikrs.first.id;
    final controller = AdhkarSessionStore.instance.startFresh(morning);
    controller.tap();
    expect(controller.isDhikrComplete(0), isTrue);

    store.markCompleted(
      dhikrId,
      at: DateTime.now().subtract(const Duration(hours: 25)),
    );

    expect(store.isCompleted(dhikrId), isFalse);
    expect(controller.isDhikrComplete(0), isFalse);
  });
}
