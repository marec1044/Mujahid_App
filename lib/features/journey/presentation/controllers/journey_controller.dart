import 'package:flutter/foundation.dart';

import '../../domain/entities/battle_type.dart';
import '../../domain/entities/daily_progress.dart';
import '../../domain/entities/journey.dart';
import '../../domain/services/battle_goals_provider.dart';
import '../../domain/use_cases/get_active_journey_use_case.dart';
import '../../domain/use_cases/get_journey_stats_use_case.dart';
import '../../domain/use_cases/get_progress_history_use_case.dart';
import '../../domain/use_cases/get_today_progress_use_case.dart';
import '../../domain/use_cases/start_journey_use_case.dart';
import '../../domain/use_cases/toggle_goal_completion_use_case.dart';
import '../../domain/use_cases/watch_active_journey_use_case.dart';

class JourneyController extends ChangeNotifier {
  JourneyController({
    required GetActiveJourney getActiveJourney,
    required StartJourney startJourney,
    required GetTodayProgress getTodayProgress,
    required ToggleGoalCompletion toggleGoalCompletion,
    required WatchActiveJourney watchActiveJourney,
    required GetJourneyStats getJourneyStats,
    required GetProgressHistory getProgressHistory,
  }) : _getActiveJourney = getActiveJourney,
       _startJourney = startJourney,
       _getTodayProgress = getTodayProgress,
       _toggleGoalCompletion = toggleGoalCompletion,
       _watchActiveJourney = watchActiveJourney,
       _getJourneyStats = getJourneyStats,
       _getProgressHistory = getProgressHistory;

  final GetActiveJourney _getActiveJourney;
  final StartJourney _startJourney;
  final GetTodayProgress _getTodayProgress;
  final ToggleGoalCompletion _toggleGoalCompletion;
  final WatchActiveJourney _watchActiveJourney;
  final GetJourneyStats _getJourneyStats;
  final GetProgressHistory _getProgressHistory;

  Journey? _activeJourney;
  DailyProgress? _todayProgress;
  List<DailyProgress> _progressHistory = [];
  int _totalDaysElapsed = 0;
  int _currentStreak = 0;
  bool _isLoading = false;
  String? _errorMessage;

  Journey? get activeJourney => _activeJourney;
  DailyProgress? get todayProgress => _todayProgress;
  List<DailyProgress> get progressHistory => _progressHistory;
  int get totalDaysElapsed => _totalDaysElapsed;
  int get currentStreak => _currentStreak;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadActiveJourney() async {
    _setLoading(true, clearError: true);

    try {
      _activeJourney = await _getActiveJourney.call();
      if (_activeJourney != null) {
        await _loadTodayProgress(_activeJourney!.id);
        await _loadProgressHistory(_activeJourney!.id);
        await _loadStats(_activeJourney!);
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> startJourney(BattleType type) async {
    _setLoading(true, clearError: true);

    try {
      _activeJourney = await _startJourney.call(battleType: type);
      await _loadTodayProgress(_activeJourney!.id);
      await _loadProgressHistory(_activeJourney!.id);
      await _loadStats(_activeJourney!);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> toggleGoal(String goalId, bool isCompleted) async {
    if (_activeJourney == null) {
      _errorMessage = 'لا توجد رحلة نشطة';
      notifyListeners();
      return;
    }

    _setLoading(true, clearError: true);

    try {
      final goals = getGoalsForBattle(_activeJourney!.battleType);
      _todayProgress = await _toggleGoalCompletion.call(
        journeyId: _activeJourney!.id,
        goalId: goalId,
        isCompleted: isCompleted,
        goals: goals,
      );
      await _loadProgressHistory(_activeJourney!.id);
      await _loadStats(_activeJourney!);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setLoading(false);
    }
  }

  Stream<Journey?> watchActiveJourney() => _watchActiveJourney.call();

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool loading, {bool clearError = false}) {
    _isLoading = loading;
    if (clearError) {
      _errorMessage = null;
    }
    notifyListeners();
  }

  Future<void> _loadTodayProgress(String journeyId) async {
    _todayProgress = await _getTodayProgress.call(journeyId: journeyId);
  }

  Future<void> _loadProgressHistory(String journeyId) async {
    _progressHistory = await _getProgressHistory.call(journeyId: journeyId);
  }

  Future<void> _loadStats(Journey journey) async {
    final stats = await _getJourneyStats.call(
      journeyId: journey.id,
      startDate: journey.startDate,
    );
    _totalDaysElapsed = stats.totalDaysElapsed;
    _currentStreak = stats.currentStreak;
  }
}
