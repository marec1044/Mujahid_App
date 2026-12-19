import 'package:shared_preferences/shared_preferences.dart';

import '../../../intelligent_reminders/domain/use_cases/record_routine_completion.dart';

/// Persists the daily Quran wird check-ins and records them for the routine
/// learner. Kept free of widget state so the toggle can be tested without
/// loading the full Mushaf catalog.
abstract final class QuranWirdStore {
  static const storageKey = 'quran.reader.completedWirdDays';

  /// Local calendar key used for [completedDays]: `yyyy-MM-dd`.
  static String dayKeyFor(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(storageKey) ?? const <String>[]).toSet();
  }

  /// Toggles [completedDays] for [now], persists the set, and records a
  /// routine completion event only when today was just marked complete.
  ///
  /// The in-memory set is mutated synchronously before the first `await`, so
  /// the page can call `setState` immediately for an instant UI response.
  static Future<Set<String>> toggle({
    required Set<String> completedDays,
    required DateTime now,
    required int khatmaDays,
    required bool hasStructuredPages,
    RecordRoutineCompletion? recorder,
  }) async {
    final todayKey = dayKeyFor(now);
    final wasCompleted = completedDays.contains(todayKey);
    if (wasCompleted) {
      completedDays.remove(todayKey);
    } else {
      completedDays.add(todayKey);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, completedDays.toList());
    if (!wasCompleted) {
      final totalUnits = hasStructuredPages ? 604 : 6236;
      await (recorder ?? RecordRoutineCompletion()).quranSession(
        sessionId: 'quran-wird-$todayKey',
        activityKey: 'khatma:$khatmaDays',
        occurredAt: now,
        count: (totalUnits / khatmaDays).ceil(),
      );
    }
    return completedDays;
  }
}
