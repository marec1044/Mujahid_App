import 'package:shared_preferences/shared_preferences.dart';

/// Persists the reader's last position in the Quran.
abstract final class QuranProgressStore {
  static const pageKey = 'quran.reader.page';
  static const surahKey = 'quran.reader.surah';

  /// Saves the last opened [surah] and, when the mushaf has page metadata,
  /// the current [page].
  static Future<void> save({required int surah, int? page}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(surahKey, surah);
    if (page != null) await prefs.setInt(pageKey, page);
  }
}
