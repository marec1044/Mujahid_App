import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists which adhkar were completed during the last 24 hours so the
/// adhkar list can show a check mark for every remembrance the user finished.
class AdhkarCompletionStore extends ChangeNotifier {
  AdhkarCompletionStore._();

  static final AdhkarCompletionStore instance = AdhkarCompletionStore._();

  /// A completed dhikr keeps its check mark for this long, then resets.
  static const retention = Duration(hours: 24);
  static const _storageKey = 'adhkar_completed_at_v1';

  final Map<String, DateTime> _completedAt = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load({DateTime? now}) async {
    final preferences = await SharedPreferences.getInstance();
    final reference = now ?? DateTime.now();
    final raw = preferences.getString(_storageKey);
    final restored = <String, DateTime>{};

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final completedAt = _parse(entry.value);
            if (completedAt == null) continue;
            if (_isExpired(completedAt, reference)) continue;
            restored[entry.key.toString()] = completedAt;
          }
        }
      } on FormatException {
        // Ignore corrupted local state and start over.
      }
    }

    _completedAt
      ..clear()
      ..addAll(restored);
    _loaded = true;
    notifyListeners();
    await _persist();
  }

  bool isCompleted(String dhikrId, {DateTime? now}) {
    final completedAt = _completedAt[dhikrId];
    if (completedAt == null) return false;
    if (!_isExpired(completedAt, now ?? DateTime.now())) return true;

    _completedAt.remove(dhikrId);
    unawaited(_persist());
    scheduleMicrotask(notifyListeners);
    return false;
  }

  DateTime? completedAt(String dhikrId, {DateTime? now}) {
    if (!isCompleted(dhikrId, now: now)) return null;
    return _completedAt[dhikrId];
  }

  void markCompleted(String dhikrId, {DateTime? at}) {
    _completedAt[dhikrId] = at ?? DateTime.now();
    unawaited(_persist());
    notifyListeners();
  }

  /// Drops completions older than 24 hours and notifies when a check mark
  /// should return to the book icon.
  bool purgeExpired({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final before = _completedAt.length;
    _completedAt.removeWhere(
      (_, completedAt) => _isExpired(completedAt, reference),
    );
    if (_completedAt.length == before) return false;

    unawaited(_persist());
    notifyListeners();
    return true;
  }

  void clear() {
    if (_completedAt.isEmpty) return;
    _completedAt.clear();
    unawaited(_persist());
    notifyListeners();
  }

  static bool _isExpired(DateTime completedAt, DateTime now) =>
      now.difference(completedAt) >= retention;

  static DateTime? _parse(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> _persist() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _completedAt.map(
          (dhikrId, completedAt) =>
              MapEntry(dhikrId, completedAt.millisecondsSinceEpoch),
        ),
      );
      await preferences.setString(_storageKey, encoded);
    } catch (error) {
      debugPrint('Could not persist adhkar completion state: $error');
    }
  }
}
