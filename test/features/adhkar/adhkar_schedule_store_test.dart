import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults enable both categories with default times', () async {
    final store = AdhkarScheduleStore.instance;
    await store.load();
    expect(store.isMorningEnabled(), isTrue);
    expect(store.isEveningEnabled(), isTrue);
    expect(store.morningTime, '06:30');
    expect(store.eveningTime, '16:30');
  });

  test('load restores saved schedule', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'adhkar_schedule_v1',
      jsonEncode({
        'morningEnabled': false,
        'eveningEnabled': true,
        'morningTime': '07:15',
        'eveningTime': '22:45',
      }),
    );
    final store = AdhkarScheduleStore.instance;
    await store.load();
    expect(store.isMorningEnabled(), isFalse);
    expect(store.isEveningEnabled(), isTrue);
    expect(store.morningTime, '07:15');
    expect(store.eveningTime, '22:45');
  });

  test('toggling and time changes persist', () async {
    final store = AdhkarScheduleStore.instance;
    await store.load();
    await store.setMorningEnabled(false);
    await store.setEveningTime('18:00');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('adhkar_schedule_v1');
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map;
    expect(decoded['morningEnabled'], isFalse);
    expect(decoded['eveningTime'], '18:00');
  });

  test(
    'general preferences persist and combined toggle enables both',
    () async {
      final store = AdhkarScheduleStore.test();
      await store.load();
      expect(store.generalEnabled, isFalse);
      expect(store.startTime, '06:00');
      expect(store.endTime, '22:00');
      await store.setGeneralEnabled(true);
      expect(
        await store.saveSalawatSettings(enabled: true, intervalMinutes: 120),
        isTrue,
      );
      await store.setIntervalMinutes(90);
      await store.setStartTime('08:00');
      await store.setEnabled(false);
      await store.load();
      expect(store.generalEnabled, isTrue);
      expect(store.salawatEnabled, isTrue);
      expect(store.salawatIntervalMinutes, 120);
      expect(store.intervalMinutes, 90);
      expect(store.startTime, '08:00');
      expect(store.enabled, isFalse);
      await store.setEnabled(true);
      expect(store.isMorningEnabled(), isTrue);
      expect(store.isEveningEnabled(), isTrue);
    },
  );

  test('failed scheduling rolls back preferences and exposes error', () async {
    final store = AdhkarScheduleStore.test();
    await store.load();
    store.onScheduleChanged = (requestPermission) async {
      if (requestPermission) throw StateError('permission denied');
    };
    await store.setGeneralEnabled(true);
    expect(store.generalEnabled, isFalse);
    expect(store.error, contains('permission denied'));
    await store.load();
    expect(store.generalEnabled, isFalse);
  });

  test('rejects invalid times and equal active boundaries', () async {
    final store = AdhkarScheduleStore.test();
    await store.load();
    await store.setMorningTime('25:99');
    expect(store.morningTime, '06:30');
    await store.setEndTime('06:00');
    expect(store.endTime, '22:00');
    expect(store.error, isNotNull);
    expect(parseAdhkarTime('24:00'), isNull);
    expect(parseAdhkarTime('12:60'), isNull);
    expect(formatAdhkarTime('06:05'), '٦:٠٥ صباحًا');
  });

  test('normalizes valid legacy times for the native scheduler', () async {
    final store = AdhkarScheduleStore.test();
    await store.load();
    await store.setMorningTime('7:5');
    expect(store.morningTime, '07:05');
  });

  test('formatAdhkarTime and parseAdhkarTime', () {
    expect(formatAdhkarTime('06:30'), '٦:٣٠ صباحًا');
    expect(formatAdhkarTime('21:30'), '٩:٣٠ مساءً');
    expect(parseAdhkarTime('07:15')?.hour, 7);
    expect(parseAdhkarTime('07:15')?.minute, 15);
    expect(parseAdhkarTime('bad'), isNull);
  });
}
