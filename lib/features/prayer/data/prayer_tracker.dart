import 'package:shared_preferences/shared_preferences.dart';

/// Small local tracker shared by the prayer log and adherence screens.
/// Values are device-local and keyed by calendar date and one of the five prayers.
abstract final class PrayerTracker {
  static String key(DateTime date, int prayerIndex) =>
      'prayer_check_${date.year}_${date.month}_${date.day}_$prayerIndex';

  static Future<List<int>> loadDailyCounts(
    DateTime firstDay,
    int dayCount,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    return List<int>.generate(dayCount, (offset) {
      final value = firstDay.add(Duration(days: offset));
      final day = DateTime(value.year, value.month, value.day);
      return List<int>.generate(
        5,
        (i) => i,
      ).where((i) => prefs.getBool(key(day, i)) ?? false).length;
    }, growable: false);
  }

  static Future<Set<int>> loadDay(DateTime day) async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (var i = 0; i < 5; i++)
        if (prefs.getBool(key(day, i)) ?? false) i,
    };
  }

  static Future<bool> setChecked(
    DateTime day,
    int prayerIndex,
    bool checked,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setBool(key(day, prayerIndex), checked);
  }
}
