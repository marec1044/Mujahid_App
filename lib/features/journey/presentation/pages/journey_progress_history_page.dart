import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../data/repositories/journey_repository_impl.dart';
import '../../domain/entities/day_completion_state.dart';
import '../../domain/entities/daily_progress.dart';
import '../controllers/journey_controller.dart';
import '../../domain/use_cases/get_active_journey_use_case.dart';
import '../../domain/use_cases/get_journey_stats_use_case.dart';
import '../../domain/use_cases/get_progress_history_use_case.dart';
import '../../domain/use_cases/get_today_progress_use_case.dart';
import '../../domain/use_cases/start_journey_use_case.dart';
import '../../domain/use_cases/toggle_goal_completion_use_case.dart';
import '../../domain/use_cases/watch_active_journey_use_case.dart';

class JourneyProgressHistoryPage extends StatefulWidget {
  const JourneyProgressHistoryPage({super.key});

  @override
  State<JourneyProgressHistoryPage> createState() =>
      _JourneyProgressHistoryPageState();
}

class _JourneyProgressHistoryPageState
    extends State<JourneyProgressHistoryPage> {
  // No DI/Provider exists in this project, so the page instantiates its own
  // JourneyController with JourneyRepositoryImpl — same pattern used by
  // battle_selection_page.dart and journey_home_page.dart.
  final _repository = JourneyRepositoryImpl();
  late final JourneyController _controller = JourneyController(
    getActiveJourney: GetActiveJourney(_repository),
    startJourney: StartJourney(_repository),
    getTodayProgress: GetTodayProgress(_repository),
    toggleGoalCompletion: ToggleGoalCompletion(_repository),
    watchActiveJourney: WatchActiveJourney(_repository),
    getJourneyStats: GetJourneyStats(_repository),
    getProgressHistory: GetProgressHistory(_repository),
  );

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    await _controller.loadActiveJourney();
  }

  String _formatDate(DateTime date) {
    final months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Color _stateColor(DayCompletionState state) {
    switch (state) {
      case DayCompletionState.completed:
        return AppColors.success;
      case DayCompletionState.partial:
        return AppColors.warning;
      case DayCompletionState.missed:
        return AppColors.border;
    }
  }

  IconData _stateIcon(DayCompletionState state) {
    switch (state) {
      case DayCompletionState.completed:
        return Icons.check_circle;
      case DayCompletionState.partial:
        return Icons.remove_circle;
      case DayCompletionState.missed:
        return Icons.error_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      appBar: AppBar(
        title: const Text(
          'تاريخ التقدم',
          style: TextStyle(
            color: AppColors.darkText,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  if (_controller.isLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    );
                  }

                  final journey = _controller.activeJourney;
                  if (journey == null) {
                    return const Center(
                      child: Text(
                        'لا توجد رحلة نشطة',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontFamily: 'Cairo',
                          fontSize: 16,
                        ),
                      ),
                    );
                  }

                  final history = _controller.progressHistory;
                  if (history.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.history,
                            color: AppColors.secondaryText,
                            size: 64,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'لسه مفيش تقدم مسجل',
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 20,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'ابدأ رحلت وسجل تقدمك اليوم',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 16,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // Sort most recent first
                  final sorted = List<DailyProgress>.from(history)
                    ..sort((a, b) => b.date.compareTo(a.date));

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: sorted.length,
                    itemBuilder: (context, index) {
                      final progress = sorted[index];
                      final dayNumber =
                          progress.date.difference(journey.startDate).inDays +
                              1;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.lightBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _stateColor(progress.state)
                                      .withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _stateIcon(progress.state),
                                  color: _stateColor(progress.state),
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'اليوم $dayNumber',
                                      style: const TextStyle(
                                        color: AppColors.darkText,
                                        fontSize: 16,
                                        fontFamily: 'Cairo',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatDate(progress.date),
                                      style: const TextStyle(
                                        color: AppColors.secondaryText,
                                        fontSize: 14,
                                        fontFamily: 'Cairo',
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _stateColor(progress.state)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _stateLabel(progress.state),
                                  style: TextStyle(
                                    color: _stateColor(progress.state),
                                    fontSize: 12,
                                    fontFamily: 'Cairo',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _stateLabel(DayCompletionState state) {
    switch (state) {
      case DayCompletionState.completed:
        return 'مكتمل';
      case DayCompletionState.partial:
        return 'نصف';
      case DayCompletionState.missed:
        return 'فات';
    }
  }
}
