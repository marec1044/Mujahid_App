import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/journey_derived.dart';
import 'journey_state.dart';

/// Loads the active journey and keeps its derived view in sync.
///
/// The cubit listens to the repository streams, refreshes derived values when
/// the app resumes, and recomputes again after midnight so «today» never
/// silently stays on yesterday's date.
class JourneyCubit extends Cubit<JourneyState> with WidgetsBindingObserver {
  JourneyCubit({required JourneyRepository repository, JourneyClock? clock})
    : _repository = repository,
      _clock = clock ?? DateTime.now,
      super(const JourneyLoading()) {
    _observeLifecycle();
    _listen();
    _scheduleMidnightRefresh();
  }

  /// A cubit that never had a signed-in user to scope data to.
  JourneyCubit.unauthenticated({JourneyClock? clock})
    : _repository = null,
      _clock = clock ?? DateTime.now,
      super(const JourneyLoading()) {
    emit(
      const JourneyError(
        'تعذّر الوصول إلى حسابك. سجّل الدخول من جديد للمتابعة.',
      ),
    );
  }

  static const _loadErrorMessage =
      'تعذّر تحميل رحلتك الآن. حاول مرة أخرى بعد لحظات.';

  final JourneyRepository? _repository;
  final JourneyClock _clock;

  StreamSubscription<Journey?>? _journeySubscription;
  StreamSubscription<List<DayAnswer>>? _answersSubscription;
  Timer? _midnightTimer;

  Journey? _activeJourney;
  List<DayAnswer> _answers = const [];

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshForToday();
    }
  }

  /// Recomputes every date-derived value using the current clock.
  void refreshForToday() {
    if (_activeJourney == null) return;
    _emitReady();
  }

  Future<void> startJourney(BattleType battleType) async {
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    try {
      await repository.startJourney(battleType);
    } catch (_) {
      _emitLoadError();
    }
  }

  Future<void> answerToday(bool completed) async {
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    if (_activeJourney == null) {
      emit(const JourneyNoActive());
      return;
    }
    try {
      await repository.answerToday(completed);
    } on StateError {
      // The journey may have ended between the tap and the write.
      emit(const JourneyNoActive());
    } catch (_) {
      _emitLoadError();
    }
  }

  Future<void> endActiveJourney() async {
    final repository = _repository;
    if (repository == null) {
      _emitUnauthenticated();
      return;
    }
    if (_activeJourney == null) {
      emit(const JourneyNoActive());
      return;
    }
    try {
      await repository.endActiveJourney();
    } on StateError {
      emit(const JourneyNoActive());
    } catch (_) {
      _emitLoadError();
    }
  }

  /// Reconnects to the repository after an error.
  Future<void> retry() async {
    if (_repository == null) {
      _emitUnauthenticated();
      return;
    }
    await _cancelSubscriptions();
    _activeJourney = null;
    _answers = const [];
    emit(const JourneyLoading());
    _listen();
  }

  void _listen() {
    final repository = _repository;
    if (repository == null) return;
    _journeySubscription = repository.watchActiveJourney().listen(
      _onJourney,
      onError: (_) => _emitLoadError(),
    );
  }

  void _onJourney(Journey? journey) {
    if (isClosed) return;
    _activeJourney = journey;
    _answersSubscription?.cancel();
    _answersSubscription = null;
    _answers = const [];

    if (journey == null) {
      emit(const JourneyNoActive());
      return;
    }

    _answersSubscription = _repository!.watchDayAnswers(journey.id).listen((
      answers,
    ) {
      if (isClosed) return;
      _answers = answers;
      _emitReady();
    }, onError: (_) => _emitLoadError());
  }

  void _emitReady() {
    if (isClosed) return;
    final journey = _activeJourney;
    if (journey == null) {
      emit(const JourneyNoActive());
      return;
    }
    emit(
      JourneyReady(
        JourneyData.from(journey: journey, answers: _answers, clock: _clock),
      ),
    );
  }

  void _emitLoadError() {
    if (isClosed) return;
    emit(const JourneyError(_loadErrorMessage));
  }

  void _emitUnauthenticated() {
    if (isClosed) return;
    emit(
      const JourneyError(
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
    await _journeySubscription?.cancel();
    await _answersSubscription?.cancel();
    _journeySubscription = null;
    _answersSubscription = null;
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
