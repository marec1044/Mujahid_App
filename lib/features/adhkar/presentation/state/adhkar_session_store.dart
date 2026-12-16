import '../../domain/entities/adhkar_category.dart';
import 'adhkar_completion_store.dart';
import 'adhkar_session_controller.dart';
import '../../../intelligent_reminders/domain/use_cases/record_routine_completion.dart';

/// In-memory session store so progress survives moving between adhkar pages.
class AdhkarSessionStore {
  AdhkarSessionStore._() {
    AdhkarCompletionStore.instance.addListener(_resetExpiredCompletions);
  }

  static final AdhkarSessionStore instance = AdhkarSessionStore._();

  final _routineRecorder = RecordRoutineCompletion();

  final Map<String, AdhkarSessionController> _sessions = {};
  final Map<String, AdhkarCategory> _categories = {};

  /// When a 24-hour window ends, clear that dhikr from any active session so
  /// the counter and the book icon return to their starting state.
  void _resetExpiredCompletions() {
    final completionStore = AdhkarCompletionStore.instance;
    for (final entry in _sessions.entries) {
      final category = _categories[entry.key];
      if (category == null) continue;

      final controller = entry.value;
      for (var i = 0; i < category.dhikrs.length; i++) {
        if (controller.isDhikrComplete(i) &&
            !completionStore.isCompleted(category.dhikrs[i].id)) {
          controller.resetDhikr(i);
        }
      }
    }
  }

  AdhkarSessionController _createController(AdhkarCategory category) {
    _categories[category.id] = category;
    return AdhkarSessionController(
      category: category,
      onDhikrCompleted: (dhikr) =>
          AdhkarCompletionStore.instance.markCompleted(dhikr.id),
      onSessionCompleted: (session) {
        _routineRecorder.adhkarSession(
          sessionId:
              'adhkar:${category.id}:${session.startedAt.microsecondsSinceEpoch}',
          categoryId: category.id,
          occurredAt: DateTime.now(),
          durationSeconds: session.elapsed.inSeconds,
        );
      },
    );
  }

  AdhkarSessionController sessionFor(AdhkarCategory category) {
    _categories[category.id] = category;
    final existing = _sessions[category.id];
    if (existing != null) return existing;

    return _sessions[category.id] = _createController(category);
  }

  /// Keeps partial progress, but a finished wird starts over next time.
  void ensureActive(AdhkarCategory category) {
    _categories[category.id] = category;
    final session = _sessions[category.id];
    if (session != null && session.isFinished) startFresh(category);
  }

  AdhkarSessionController startFresh(AdhkarCategory category) {
    final session = _createController(category);
    _sessions[category.id] = session;
    return session;
  }
}
