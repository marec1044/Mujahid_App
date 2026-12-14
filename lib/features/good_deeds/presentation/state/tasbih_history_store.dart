import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One saved misbaha count: the dhikr, the target it was counted against,
/// how many times it was repeated and when it was saved.
class TasbihHistoryEntry {
  const TasbihHistoryEntry({
    required this.dhikr,
    required this.target,
    required this.count,
    required this.savedAt,
  });

  final String dhikr;
  final int target;
  final int count;
  final DateTime savedAt;

  bool get isUnlimited => target <= 0;

  Map<String, Object> toJson() => {
    'dhikr': dhikr,
    'target': target,
    'count': count,
    'savedAt': savedAt.toIso8601String(),
  };

  static TasbihHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;

    final dhikr = raw['dhikr'];
    final target = raw['target'];
    final count = raw['count'];
    final savedAt = raw['savedAt'];

    if (dhikr is! String || dhikr.trim().isEmpty) return null;
    if (target is! int || count is! int || count < 0) return null;

    final parsedAt = savedAt is String ? DateTime.tryParse(savedAt) : null;
    return TasbihHistoryEntry(
      dhikr: dhikr.trim(),
      target: target,
      count: count,
      savedAt: parsedAt ?? DateTime.now(),
    );
  }
}

/// Stores the user's saved counts on the device, newest first.
class TasbihHistoryStore {
  TasbihHistoryStore({bool persist = true}) : _persistEnabled = persist;

  static const storageKey = 'good_deeds_tasbih_history_v1';
  static const maxEntries = 200;

  final bool _persistEnabled;

  Future<List<TasbihHistoryEntry>> load() async {
    if (!_persistEnabled) return const [];

    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(storageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final entries = <TasbihHistoryEntry>[];
      for (final item in decoded) {
        final entry = TasbihHistoryEntry.fromJson(item);
        if (entry != null) entries.add(entry);
      }
      entries.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return entries;
    } on FormatException {
      return const [];
    } catch (error) {
      debugPrint('Could not load the misbaha history: $error');
      return const [];
    }
  }

  /// Prepends [entry] and returns the updated history.
  Future<List<TasbihHistoryEntry>> add(TasbihHistoryEntry entry) async {
    final entries = <TasbihHistoryEntry>[entry, ...await load()];
    if (entries.length > maxEntries) {
      entries.removeRange(maxEntries, entries.length);
    }
    await _persist(entries);
    return entries;
  }

  Future<void> clear() async {
    if (!_persistEnabled) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(storageKey);
    } catch (error) {
      debugPrint('Could not clear the misbaha history: $error');
    }
  }

  Future<void> _persist(List<TasbihHistoryEntry> entries) async {
    if (!_persistEnabled) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        storageKey,
        jsonEncode(entries.map((entry) => entry.toJson()).toList()),
      );
    } catch (error) {
      debugPrint('Could not persist the misbaha history: $error');
    }
  }
}
