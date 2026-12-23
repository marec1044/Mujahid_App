import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/challenge.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/services/challenge_derived.dart';
import 'challenge_state.dart';

/// Loads the active challenge and keeps its derived view in sync.
///
/// The cubit listens to the repository streams, refreshes derived values when
/// the app resumes, and recomputes again after midnight so «today» never
/// silently stays on yesterday's date.
class ChallengeCubit extends Cubit<ChallengeState> with WidgetsBindingObserver {
  ChallengeCubit({
    required ChallengeRepository repository,
    ChallengeClock? clock,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now,
       super(const ChallengeLoading()) {
    _observeLifecycle();
    _listen();
    _scheduleMidnightRefresh();
  }

  /// A cubit that never had a signed-in user to scope data to.
  ChallengeCubit.unauthenticated({ChallengeClock? clock})
    : _repository = null,
      _clock = clock ?? DateTime.now,
      super(const ChallengeLoading()) {
    emit(
      const ChallengeError(
        'تعذّر الوصول إلى حسابك. سجّل الدخول من جديد للمتابعة.',
      ),
    );
  }

  static const _loadErrorMessage =
      'تعذّر تحميل تحديك الآن. حاول مرة أخرى بعد لحظات.';

  final ChallengeRepository? _repository;
  final ChallengeClock _clock;

  StreamSubscription<Challenge?>? _challengeSubscription;
  StreamSubscription<List<TaskRecord>>? _recordsSubscription;
  Timer? _midnightTimer;

  Challenge? _activeChallenge;
  List<TaskRecord> _records = const [];
  bool _ending = false;
  bool _endFailed = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshForToday();
    }
  }

  /// Recomputes every date-derived value using the current clock.
  void refreshForToday() {
    if (_activeChallenge == null) return;
    _emitReady();
  }

  Future<void> startChallenge() async {
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    try {
      await repository.startChallenge();
    } catch (_) {
      _emitLoadError();
    }
  }

  /// Toggles one task on the current challenge day.
  Future<void> setTask(ChallengeTask task, bool done) async {
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    final challenge = _activeChallenge;
    if (challenge == null) {
      emit(const ChallengeNotStarted());
      return;
    }
    try {
      final dayIndex = challengeCurrentDay(challenge.startDate, _clock);
      await repository.setTask(dayIndex, task, done);
    } on RangeError {
      _emitLoadError();
    } on StateError {
      // Midnight may have moved the editable day, or another screen may have
      // ended the challenge between the tap and this write. Recompute calmly
      // instead of surfacing a destructive error.
      if (_activeChallenge == null) {
        emit(const ChallengeNotStarted());
      } else {
        _emitReady();
      }
    } catch (_) {
      _emitLoadError();
    }
  }

  Future<void> endActiveChallenge() async {
    if (_ending) return;
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    if (_activeChallenge == null) {
      emit(const ChallengeNotStarted());
      return;
    }
    _ending = true;
    _endFailed = false;
    try {
      await repository.endActiveChallenge();
      _ending = false;
      if (isClosed) return;
      _emitReady();
    } catch (error) {
      _ending = false;
      if (isClosed) return;
      if (error is StateError && _activeChallenge == null) {
        emit(const ChallengeNotStarted());
        return;
      }
      _endFailed = true;
      final message = switch (error) {
        FirebaseException(code: 'permission-denied') =>
          'تعذّر إنهاء التحدي لأن صلاحية الحفظ مرفوضة. حاول تسجيل الدخول مجددًا أو تواصل مع الدعم.',
        FirebaseException(code: 'unavailable') =>
          'تعذّر إنهاء التحدي بسبب الاتصال. تأكد من الإنترنت وحاول مرة أخرى.',
        _ => 'تعذّر إنهاء التحدي وحفظ التغيير. حاول مرة أخرى.',
      };
      emit(ChallengeError(message, title: 'تعذّر إنهاء التحدي'));
    }
  }

  /// Reconnects to the repository after an error.
  Future<void> retry() async {
    if (_repository == null) {
      _emitUnauthenticated();
      return;
    }
    await _cancelSubscriptions();
    _endFailed = false;
    _activeChallenge = null;
    _records = const [];
    emit(const ChallengeLoading());
    _listen();
  }

  void _listen() {
    final repository = _repository;
    if (repository == null) return;
    _challengeSubscription = repository.watchActiveChallenge().listen(
      _onChallenge,
      onError: (_) => _emitLoadError(),
    );
  }

  void _onChallenge(Challenge? challenge) {
    if (isClosed) return;
    _activeChallenge = challenge;
    _recordsSubscription?.cancel();
    _recordsSubscription = null;
    _records = const [];

    if (challenge == null) {
      if (!_ending && !_endFailed) emit(const ChallengeNotStarted());
      return;
    }

    _recordsSubscription = _repository!.watchTaskRecords(challenge.id).listen((
      records,
    ) {
      if (isClosed) return;
      _records = records;
      _emitReady();
    }, onError: (_) => _emitLoadError());
  }

  void _emitReady() {
    if (isClosed || _ending || _endFailed) return;
    final challenge = _activeChallenge;
    if (challenge == null) {
      emit(const ChallengeNotStarted());
      return;
    }

    final data = ChallengeData.from(
      challenge: challenge,
      records: _records,
      clock: _clock,
    );
    emit(
      data.isComplete ? ChallengeCompleted(data) : ChallengeInProgress(data),
    );
  }

  void _emitLoadError() {
    if (isClosed) return;
    emit(const ChallengeError(_loadErrorMessage));
  }

  void _emitUnauthenticated() {
    if (isClosed) return;
    emit(
      const ChallengeError(
        'تعذّر الوصول إلى حسابك. سجّل الدخول من جديد للمتابعة.',
      ),
    );
  }

  void _observeLifecycle() {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // Plain unit tests may not have a widgets binding.
    }
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = _clock();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    var delay = nextMidnight.difference(now);
    if (delay <= Duration.zero) delay = const Duration(seconds: 1);
    _midnightTimer = Timer(delay, () {
      refreshForToday();
      _scheduleMidnightRefresh();
    });
  }

  Future<void> _cancelSubscriptions() async {
    await _challengeSubscription?.cancel();
    await _recordsSubscription?.cancel();
    _challengeSubscription = null;
    _recordsSubscription = null;
  }

  @override
  Future<void> close() async {
    _midnightTimer?.cancel();
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {
      // No binding in plain unit tests.
    }
    await _cancelSubscriptions();
    return super.close();
  }
}
