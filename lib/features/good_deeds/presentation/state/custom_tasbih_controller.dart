import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CustomTasbihTapResult { counted, completed, ignored }

/// A user-defined dhikr session: the user writes the remembrance and chooses
/// one of the available targets, then counts it with the misbaha.
class CustomTasbihController extends ChangeNotifier {
  CustomTasbihController({bool persist = true}) : _persistEnabled = persist;

  static const storageKey = 'good_deeds_custom_tasbih_v1';
  static const unlimitedTarget = 0;
  static const targets = <int>[33, 100, 1000, unlimitedTarget];

  final bool _persistEnabled;

  String _dhikr = '';
  int _target = 33;
  int _count = 0;
  bool _loaded = false;

  bool get isLoaded => _loaded;
  String get dhikr => _dhikr;
  bool get hasDhikr => _dhikr.trim().isNotEmpty;
  int get target => _target;
  int get count => _count;
  bool get isUnlimited => _target == unlimitedTarget;
  bool get isCompleted => hasDhikr && !isUnlimited && _count >= _target;
  double get progress => _target <= 0 ? 0 : (_count / _target).clamp(0.0, 1.0);

  /// Restores the user's saved dhikr and count.
  Future<void> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final savedDhikr = decoded['dhikr'];
          final savedTarget = decoded['target'];
          final savedCount = decoded['count'];
          if (savedDhikr is String) _dhikr = savedDhikr;
          if (savedTarget is int && targets.contains(savedTarget)) {
            _target = savedTarget;
          }
          if (savedCount is int && savedCount > 0) {
            _count = _target > 0 ? savedCount.clamp(0, _target) : savedCount;
          }
        }
      }
    } on FormatException {
      // Corrupted local state: start over.
    } catch (error) {
      debugPrint('Could not restore the custom misbaha: $error');
    }

    _loaded = true;
    notifyListeners();
  }

  /// Starts a new session with the given dhikr and target.
  void start(String dhikr, {int? target}) {
    final trimmed = dhikr.trim();
    if (trimmed.isEmpty) return;

    _dhikr = trimmed;
    if (target != null && targets.contains(target)) _target = target;
    _count = 0;
    notifyListeners();
    unawaited(_persist());
  }

  CustomTasbihTapResult tap() {
    if (!hasDhikr || isCompleted) return CustomTasbihTapResult.ignored;

    _count++;
    final completed = !isUnlimited && _count >= _target;
    notifyListeners();
    unawaited(_persist());
    return completed
        ? CustomTasbihTapResult.completed
        : CustomTasbihTapResult.counted;
  }

  void resetCount() {
    if (_count == 0) return;
    _count = 0;
    notifyListeners();
    unawaited(_persist());
  }

  /// Clears the dhikr entirely and returns to the writing screen.
  void clear() {
    _dhikr = '';
    _count = 0;
    _target = 33;
    notifyListeners();
    unawaited(_persist());
  }

  Future<void> _persist() async {
    if (!_persistEnabled) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        storageKey,
        jsonEncode({'dhikr': _dhikr, 'target': _target, 'count': _count}),
      );
    } catch (error) {
      debugPrint('Could not persist the custom misbaha: $error');
    }
  }
}
