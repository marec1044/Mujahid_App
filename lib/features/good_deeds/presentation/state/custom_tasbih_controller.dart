import 'package:flutter/foundation.dart';

enum CustomTasbihTapResult { counted, completed, ignored }

/// A user-defined dhikr session: the user writes the remembrance and chooses
/// one of the available targets, then counts it with the misbaha.
///
/// The counter is intentionally in-memory only: leaving the screen starts a
/// fresh session with no saved count.
class CustomTasbihController extends ChangeNotifier {
  static const unlimitedTarget = 0;
  static const targets = <int>[33, 100, 1000, unlimitedTarget];

  String _dhikr = '';
  int _target = 33;
  int _count = 0;
  String _sessionId = '';
  DateTime? _startedAt;

  String get dhikr => _dhikr;
  bool get hasDhikr => _dhikr.trim().isNotEmpty;
  int get target => _target;
  int get count => _count;
  String get sessionId => _sessionId;
  DateTime? get startedAt => _startedAt;
  bool get isUnlimited => _target == unlimitedTarget;
  bool get isCompleted => hasDhikr && !isUnlimited && _count >= _target;
  double get progress => _target <= 0 ? 0 : (_count / _target).clamp(0.0, 1.0);

  /// Starts a new session with the given dhikr and target.
  void start(String dhikr, {int? target}) {
    final trimmed = dhikr.trim();
    if (trimmed.isEmpty) return;

    _dhikr = trimmed;
    if (target != null && targets.contains(target)) _target = target;
    _count = 0;
    _sessionId = 'tasbih:${DateTime.now().microsecondsSinceEpoch}';
    _startedAt = DateTime.now();
    notifyListeners();
  }

  CustomTasbihTapResult tap() {
    if (!hasDhikr || isCompleted) return CustomTasbihTapResult.ignored;

    _count++;
    final completed = !isUnlimited && _count >= _target;
    notifyListeners();
    return completed
        ? CustomTasbihTapResult.completed
        : CustomTasbihTapResult.counted;
  }

  void resetCount() {
    if (_count == 0) return;
    _count = 0;
    notifyListeners();
  }

  /// Clears the dhikr entirely and returns to the writing screen.
  void clear() {
    _dhikr = '';
    _count = 0;
    _target = 33;
    _sessionId = '';
    _startedAt = null;
    notifyListeners();
  }
}
