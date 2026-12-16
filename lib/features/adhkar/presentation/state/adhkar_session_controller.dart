import 'package:flutter/foundation.dart';

import '../../domain/entities/adhkar_category.dart';
import '../../domain/entities/dhikr.dart';

enum AdhkarTapResult { counted, dhikrCompleted, sessionCompleted, ignored }

typedef DhikrCompletedCallback = void Function(Dhikr dhikr);
typedef SessionCompletedCallback =
    void Function(AdhkarSessionController session);

/// Holds one category's tap counts and the dhikr currently in progress.
class AdhkarSessionController extends ChangeNotifier {
  AdhkarSessionController({
    required this.category,
    DateTime? startedAt,
    this.onDhikrCompleted,
    this.onSessionCompleted,
  }) : _startedAt = startedAt ?? DateTime.now(),
       _counts = List<int>.filled(category.dhikrs.length, 0);

  final AdhkarCategory category;

  /// Called once a dhikr reaches its target so it can be persisted for 24h.
  final DhikrCompletedCallback? onDhikrCompleted;
  final SessionCompletedCallback? onSessionCompleted;

  final List<int> _counts;
  DateTime _startedAt;
  DateTime? _finishedAt;
  int _currentIndex = 0;
  bool _finished = false;

  List<int> get counts => List<int>.unmodifiable(_counts);
  int get currentIndex => _currentIndex;
  bool get isFinished => _finished;
  DateTime get startedAt => _startedAt;

  Dhikr get currentDhikr => category.dhikrs[_currentIndex];
  int get currentCount => _counts[_currentIndex];
  int get currentTarget => currentDhikr.targetCount;
  bool get isCurrentComplete => currentCount >= currentTarget;

  int get totalRepeats => category.totalRepeats;
  int get completedRepeats => _sumCompletedRepeats();
  int get totalTaps => _counts.fold(0, (total, count) => total + count);
  int get completedDhikrCount => List<int>.generate(
    category.dhikrs.length,
    (i) => i,
  ).where(isDhikrComplete).length;

  Duration get elapsed =>
      (_finishedAt ?? DateTime.now()).difference(_startedAt);

  int get elapsedMinutes {
    final minutes = (elapsed.inSeconds / 60).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  bool isDhikrComplete(int index) =>
      _counts[index] >= category.dhikrs[index].targetCount;

  void selectDhikr(int index, {bool notify = true}) {
    final safeIndex = index < 0
        ? 0
        : (index >= category.dhikrs.length
              ? category.dhikrs.length - 1
              : index);
    if (safeIndex == _currentIndex) return;
    _currentIndex = safeIndex;
    if (notify) notifyListeners();
  }

  /// Returns the next unfinished dhikr after the current one, wrapping around.
  int? nextIncompleteIndex() {
    for (var i = _currentIndex + 1; i < category.dhikrs.length; i++) {
      if (!isDhikrComplete(i)) return i;
    }
    for (var i = 0; i < category.dhikrs.length; i++) {
      if (!isDhikrComplete(i)) return i;
    }
    return null;
  }

  int resumeIndex() {
    if (!isDhikrComplete(_currentIndex)) return _currentIndex;
    return nextIncompleteIndex() ?? category.dhikrs.length - 1;
  }

  AdhkarTapResult tap() {
    if (_finished || isCurrentComplete) return AdhkarTapResult.ignored;

    _counts[_currentIndex]++;
    if (isCurrentComplete) {
      onDhikrCompleted?.call(currentDhikr);
    }
    notifyListeners();

    if (!isCurrentComplete) return AdhkarTapResult.counted;

    if (completedDhikrCount == category.dhikrs.length) {
      _finished = true;
      _finishedAt = DateTime.now();
      onSessionCompleted?.call(this);
      notifyListeners();
      return AdhkarTapResult.sessionCompleted;
    }

    return AdhkarTapResult.dhikrCompleted;
  }

  void reset() {
    for (var i = 0; i < _counts.length; i++) {
      _counts[i] = 0;
    }
    _currentIndex = 0;
    _finished = false;
    _finishedAt = null;
    _startedAt = DateTime.now();
    notifyListeners();
  }

  /// Clears one dhikr after its 24-hour completion window elapses so the
  /// user can read it again.
  void resetDhikr(int index) {
    if (index < 0 || index >= _counts.length) return;
    if (_counts[index] == 0 && !_finished) return;

    _counts[index] = 0;
    _finished = false;
    _finishedAt = null;
    notifyListeners();
  }

  int _sumCompletedRepeats() {
    var total = 0;
    for (var i = 0; i < category.dhikrs.length; i++) {
      final target = category.dhikrs[i].targetCount;
      total += _counts[i] > target ? target : _counts[i];
    }
    return total;
  }
}
