import 'dart:async';

import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/entities/journey_status.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';

/// In-memory [JourneyRepository] used by tests and previews.
///
/// Nothing is persisted. The clock is injectable so day boundaries and
/// streaks can be tested deterministically.
class FakeJourneyRepository implements JourneyRepository {
  FakeJourneyRepository({JourneyClock? clock}) : _clock = clock ?? DateTime.now;

  final JourneyClock _clock;
  final List<Journey> _journeys = [];
  final Map<String, Map<DateTime, DayAnswer>> _answersByJourney = {};
  final StreamController<Journey?> _journeyChanges =
      StreamController<Journey?>.broadcast();
  final StreamController<void> _allJourneyChanges =
      StreamController<void>.broadcast();
  final StreamController<String> _answerChanges =
      StreamController<String>.broadcast();

  int _sequence = 0;

  @override
  Stream<List<Journey>> watchJourneys() async* {
    yield _sortedJourneys();
    yield* _allJourneyChanges.stream.map((_) => _sortedJourneys());
  }

  @override
  Stream<Journey?> watchActiveJourney() async* {
    yield _activeJourney;
    yield* _journeyChanges.stream;
  }

  @override
  Future<Journey> startJourney(BattleType battleType) async {
    final now = _clock();

    // Enforce the invariant: only one active journey at a time.
    for (var index = 0; index < _journeys.length; index++) {
      final journey = _journeys[index];
      if (journey.status == JourneyStatus.active) {
        _journeys[index] = journey.copyWith(
          status: JourneyStatus.ended,
          endedAt: now,
        );
      }
    }

    final journey = Journey(
      id: 'fake-journey-${now.microsecondsSinceEpoch}-${_sequence++}',
      battleType: battleType,
      status: JourneyStatus.active,
      startedAt: now,
      startDate: journeyDateOnly(now),
    );
    _journeys.add(journey);
    _answersByJourney[journey.id] = <DateTime, DayAnswer>{};
    _journeyChanges.add(_activeJourney);
    _allJourneyChanges.add(null);
    return journey;
  }

  @override
  Future<void> endActiveJourney() async {
    final active = _activeJourney;
    if (active == null) {
      throw StateError('Cannot end a journey when none is active.');
    }

    final index = _journeys.indexOf(active);
    _journeys[index] = active.copyWith(
      status: JourneyStatus.ended,
      endedAt: _clock(),
    );
    _journeyChanges.add(_activeJourney);
    _allJourneyChanges.add(null);
  }

  @override
  Future<void> answerToday(bool completed) async {
    final active = _activeJourney;
    if (active == null) {
      throw StateError('Cannot answer a day without an active journey.');
    }

    final today = journeyDateOnly(_clock());
    final answers = _answersByJourney.putIfAbsent(
      active.id,
      () => <DateTime, DayAnswer>{},
    );
    answers[today] = DayAnswer(
      date: today,
      answer: completed ? DayAnswerValue.completed : DayAnswerValue.missed,
    );
    _answerChanges.add(active.id);
  }

  @override
  Stream<List<DayAnswer>> watchDayAnswers(String journeyId) async* {
    yield _answersFor(journeyId);
    yield* _answerChanges.stream
        .where((id) => id == journeyId)
        .map((_) => _answersFor(journeyId));
  }

  /// Seeds a journey and its answers. Intended for tests and previews so a
  /// mid-journey state can be rendered without waiting for real dates.
  void seedJourney(Journey journey, Iterable<DayAnswer> answers) {
    _journeys.removeWhere((existing) => existing.id == journey.id);
    _journeys.add(journey);
    _answersByJourney[journey.id] = {
      for (final answer in answers)
        journeyDateOnly(answer.date): answer.copyWith(
          date: journeyDateOnly(answer.date),
        ),
    };
    _journeyChanges.add(_activeJourney);
    _answerChanges.add(journey.id);
    _allJourneyChanges.add(null);
  }

  /// Convenience seed for an already-active journey.
  Journey seedActiveJourney({
    required BattleType battleType,
    required DateTime startDate,
    Iterable<DayAnswer> answers = const [],
    String? id,
    DateTime? startedAt,
  }) {
    final start = journeyDateOnly(startDate);
    final journey = Journey(
      id: id ?? 'seeded-journey-${_sequence++}',
      battleType: battleType,
      status: JourneyStatus.active,
      startedAt: startedAt ?? start,
      startDate: start,
    );
    seedJourney(journey, answers);
    return journey;
  }

  /// Closes the streams. Call when the repository is no longer needed.
  void dispose() {
    _journeyChanges.close();
    _allJourneyChanges.close();
    _answerChanges.close();
  }

  List<Journey> _sortedJourneys() {
    final journeys = List<Journey>.of(_journeys)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return List<Journey>.unmodifiable(journeys);
  }

  Journey? get _activeJourney {
    final active =
        _journeys
            .where((journey) => journey.status == JourneyStatus.active)
            .toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return active.isEmpty ? null : active.first;
  }

  List<DayAnswer> _answersFor(String journeyId) {
    final answers = _answersByJourney[journeyId]?.values.toList() ?? [];
    answers.sort((a, b) => a.date.compareTo(b.date));
    return List<DayAnswer>.unmodifiable(answers);
  }
}
