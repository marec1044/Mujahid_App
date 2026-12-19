import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/prayer/data/prayer_tracker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('setChecked and loadDay round-trip for one calendar day', () async {
    final day = DateTime(2026, 12, 19);
    await PrayerTracker.setChecked(day, 0, true);
    await PrayerTracker.setChecked(day, 2, true);
    await PrayerTracker.setChecked(day, 4, true);

    expect(await PrayerTracker.loadDay(day), {0, 2, 4});

    await PrayerTracker.setChecked(day, 2, false);
    expect(await PrayerTracker.loadDay(day), {0, 4});
  });

  test('checks on different dates are isolated', () async {
    final today = DateTime(2026, 12, 19, 22, 30);
    final yesterday = DateTime(2026, 12, 18);
    await PrayerTracker.setChecked(today, 1, true);
    await PrayerTracker.setChecked(yesterday, 3, true);

    expect(await PrayerTracker.loadDay(today), {1});
    expect(await PrayerTracker.loadDay(yesterday), {3});
  });

  test('loadDailyCounts counts all five prayers per day', () async {
    final firstDay = DateTime(2026, 12, 17, 15, 45);
    final day1 = DateTime(2026, 12, 17);
    final day2 = DateTime(2026, 12, 18);
    final day3 = DateTime(2026, 12, 19);

    await PrayerTracker.setChecked(day1, 0, true);
    await PrayerTracker.setChecked(day1, 4, true);
    await PrayerTracker.setChecked(day2, 1, true);
    await PrayerTracker.setChecked(day2, 2, true);
    await PrayerTracker.setChecked(day2, 3, true);
    for (var i = 0; i < 5; i++) {
      await PrayerTracker.setChecked(day3, i, true);
    }

    expect(await PrayerTracker.loadDailyCounts(firstDay, 3), [2, 3, 5]);
    expect(await PrayerTracker.loadDailyCounts(firstDay, 0), isEmpty);
  });

  test('key format includes date and prayer index', () {
    expect(
      PrayerTracker.key(DateTime(2026, 1, 5, 23, 59), 4),
      'prayer_check_2026_1_5_4',
    );
  });
}
