import 'dart:async';

import '../../domain/challenge_constants.dart';
import '../../domain/entities/challenge.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/services/challenge_derived.dart';

/// In-memory [ChallengeRepository] used by tests, previews and, until the real
/// persistence lands, the app itself.
///
/// Only explicit task changes are stored. Every derived value comes from
/// [challenge_derived.dart] using the injected [clock].
class FakeChallengeRepository implements ChallengeRepository {
  FakeChallengeRepository({ChallengeClock? clock})
    : _clock = clock ?? DateTime.now;

  final ChallengeClock _clock;
  final List<Challenge> _challenges = [];
  final Map<String, Map<(int, ChallengeTask), TaskRecord>> _recordsByChallenge =
      {};
  final StreamController<Challenge?> _challengeChanges =
      StreamController<Challenge?>.broadcast();
  final StreamController<String> _recordChanges =
      StreamController<String>.broadcast();

  int _sequence = 0;

  @override
  Stream<Challenge?> watchActiveChallenge() async* {
    yield _activeChallenge;
    yield* _challengeChanges.stream;
  }

  @override
  Future<Challenge> startChallenge() async {
    final now = _clock();

    // Enforce the invariant: only one active challenge at a time.
    for (var index = 0; index < _challenges.length; index++) {
      final challenge = _challenges[index];
      if (challenge.status == ChallengeStatus.active) {
        _challenges[index] = challenge.copyWith(
          status: ChallengeStatus.abandoned,
        );
      }
    }

    final challenge = Challenge(
      id: 'fake-challenge-${now.microsecondsSinceEpoch}-${_sequence++}',
      status: ChallengeStatus.active,
      startedAt: now,
      startDate: challengeDateOnly(now),
    );
    _challenges.add(challenge);
    _recordsByChallenge[challenge.id] = {};
    _challengeChanges.add(_activeChallenge);
    return challenge;
  }

  @override
  Future<void> endActiveChallenge() async {
    final active = _activeChallenge;
    if (active == null) {
      throw StateError('Cannot end a challenge when none is active.');
    }

    final index = _challenges.indexOf(active);
    _challenges[index] = active.copyWith(status: ChallengeStatus.abandoned);
    _challengeChanges.add(_activeChallenge);
  }

  @override
  Future<void> setTask(int dayIndex, ChallengeTask task, bool done) async {
    final active = _activeChallenge;
    if (active == null) {
      throw StateError('Cannot update a task without an active challenge.');
    }
    if (dayIndex < 1 || dayIndex > kChallengeDayCount) {
      throw RangeError.range(dayIndex, 1, kChallengeDayCount, 'dayIndex');
    }
    if (!challengeCanEditToday(active.startDate, _clock)) {
      throw StateError('The challenge day is no longer editable.');
    }
    if (dayIndex != challengeCurrentDay(active.startDate, _clock)) {
      throw StateError('Only the current challenge day can be edited.');
    }

    _recordsFor(active.id)[(dayIndex, task)] = TaskRecord(
      dayIndex: dayIndex,
      task: task,
      done: done,
      source: ChallengeTaskSource.manual,
    );
    _recordChanges.add(active.id);
  }

  @override
  Stream<List<TaskRecord>> watchTaskRecords(String challengeId) async* {
    yield _recordsList(challengeId);
    yield* _recordChanges.stream
        .where((id) => id == challengeId)
        .map((_) => _recordsList(challengeId));
  }

  /// Seeds a challenge and its explicit records. Intended for tests, previews
  /// and future migrations; it bypasses the current-day write restriction.
  Challenge seedChallenge({
    required DateTime startDate,
    DateTime? startedAt,
    ChallengeStatus status = ChallengeStatus.active,
    String? id,
    Iterable<TaskRecord> records = const [],
  }) {
    final start = challengeDateOnly(startDate);
    if (status == ChallengeStatus.active) {
      for (var index = 0; index < _challenges.length; index++) {
        final challenge = _challenges[index];
        if (challenge.status == ChallengeStatus.active) {
          _challenges[index] = challenge.copyWith(
            status: ChallengeStatus.abandoned,
          );
        }
      }
    }

    final challenge = Challenge(
      id: id ?? 'seeded-challenge-${_sequence++}',
      status: status,
      startedAt: startedAt ?? start,
      startDate: start,
    );
    _challenges.add(challenge);
    _recordsFor(challenge.id);
    for (final record in records) {
      if (record.dayIndex < 1 || record.dayIndex > kChallengeDayCount) {
        continue;
      }
      _recordsByChallenge[challenge.id]![(record.dayIndex, record.task)] =
          record;
    }
    _challengeChanges.add(_activeChallenge);
    _recordChanges.add(challenge.id);
    return challenge;
  }

  /// Convenience seed for an already-active challenge.
  Challenge seedActiveChallenge({
    required DateTime startDate,
    Iterable<TaskRecord> records = const [],
    DateTime? startedAt,
    String? id,
  }) => seedChallenge(
    startDate: startDate,
    startedAt: startedAt,
    id: id,
    records: records,
  );

  /// Appends or replaces explicit records for [challengeId] without the
  /// current-day restriction. Tests use this to build arbitrary histories.
  void seedRecords(String challengeId, Iterable<TaskRecord> records) {
    final target = _recordsFor(challengeId);
    for (final record in records) {
      if (record.dayIndex < 1 || record.dayIndex > kChallengeDayCount) {
        continue;
      }
      target[(record.dayIndex, record.task)] = record;
    }
    _recordChanges.add(challengeId);
  }

  /// Closes the streams. Call when the repository is no longer needed.
  void dispose() {
    _challengeChanges.close();
    _recordChanges.close();
  }

  Challenge? get _activeChallenge {
    final active =
        _challenges
            .where((challenge) => challenge.status == ChallengeStatus.active)
            .toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return active.isEmpty ? null : active.first;
  }

  Map<(int, ChallengeTask), TaskRecord> _recordsFor(String challengeId) =>
      _recordsByChallenge.putIfAbsent(
        challengeId,
        () => <(int, ChallengeTask), TaskRecord>{},
      );

  List<TaskRecord> _recordsList(String challengeId) {
    final records = _recordsByChallenge[challengeId]?.values.toList() ?? [];
    records.sort((a, b) {
      final byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      return a.task.index.compareTo(b.task.index);
    });
    return List<TaskRecord>.unmodifiable(records);
  }
}
