import '../../data/local/adhkar_catalog.dart';
import 'adhkar_completion_store.dart';
import 'adhkar_session_controller.dart';

/// In-memory session store so progress survives moving between adhkar pages.
class AdhkarSessionStore {
  AdhkarSessionStore._() {
    AdhkarCompletionStore.instance.addListener(_resetExpiredCompletions);
  }

  static final AdhkarSessionStore instance = AdhkarSessionStore._();

  final Map<String, AdhkarSessionController> _sessions = {};

  /// When a 24-hour window ends, clear that dhikr from any active session so
  /// the counter and the book icon return to their starting state.
  void _resetExpiredCompletions() {
    final completionStore = AdhkarCompletionStore.instance;
    for (final entry in _sessions.entries) {
      final category = AdhkarCatalog.byId(entry.key);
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

  AdhkarSessionController _createController(String categoryId) {
    final category = AdhkarCatalog.byId(categoryId);
    if (category == null) {
      throw ArgumentError.value(categoryId, 'categoryId', 'Unknown category');
    }
    return AdhkarSessionController(
      category: category,
      onDhikrCompleted: (dhikr) =>
          AdhkarCompletionStore.instance.markCompleted(dhikr.id),
    );
  }

  AdhkarSessionController sessionFor(String categoryId) {
    final existing = _sessions[categoryId];
    if (existing != null) return existing;

    return _sessions[categoryId] = _createController(categoryId);
  }

  /// Keeps partial progress, but a finished wird starts over next time.
  void ensureActive(String categoryId) {
    final session = _sessions[categoryId];
    if (session != null && session.isFinished) startFresh(categoryId);
  }

  AdhkarSessionController startFresh(String categoryId) {
    final session = _createController(categoryId);
    _sessions[categoryId] = session;
    return session;
  }
}
