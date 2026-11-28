import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/services/battle_goals_provider.dart';
import '../../domain/services/battle_type_display.dart';
import '../../data/repositories/journey_repository_impl.dart';
import '../controllers/journey_controller.dart';
import '../../domain/use_cases/get_active_journey_use_case.dart';
import '../../domain/use_cases/get_journey_stats_use_case.dart';
import '../../domain/use_cases/get_today_progress_use_case.dart';
import '../../domain/use_cases/start_journey_use_case.dart';
import '../../domain/use_cases/toggle_goal_completion_use_case.dart';
import '../../domain/use_cases/watch_active_journey_use_case.dart';

class JourneyHomePage extends StatefulWidget {
  const JourneyHomePage({super.key});

  @override
  State<JourneyHomePage> createState() => _JourneyHomePageState();
}

class _JourneyHomePageState extends State<JourneyHomePage> {
  final _repository = JourneyRepositoryImpl();
  late final JourneyController _controller = JourneyController(
    getActiveJourney: GetActiveJourney(_repository),
    startJourney: StartJourney(_repository),
    getTodayProgress: GetTodayProgress(_repository),
    toggleGoalCompletion: ToggleGoalCompletion(_repository),
    watchActiveJourney: WatchActiveJourney(_repository),
    getJourneyStats: GetJourneyStats(_repository),
  );

  @override
  void initState() {
    super.initState();
    _controller.loadActiveJourney();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isGoalCompleted(String goalId) {
    final completions = _controller.todayProgress?.goalCompletions;
    if (completions == null) return false;
    return completions.any((c) => c.goalId == goalId && c.isCompleted);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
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
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 60),
                        const Icon(
                          Icons.flag_outlined,
                          color: AppColors.secondaryText,
                          size: 64,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'لم تبدأ رحلة بعد',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 24,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'اختر معركتك الأولى لتبدأ رحلتك',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 16,
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () {
                              context.go(AppRoutes.battleSelection);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'اختر معركتك',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 18,
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  // Normal journey UI
                  final goals = getGoalsForBattle(journey.battleType);
                  final todayProgress = _controller.todayProgress;
                  final completions = todayProgress?.goalCompletions ?? [];
                  final completedCount =
                      completions.where((c) => c.isCompleted).length;
                  final totalGoals = goals.length;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        journey.battleType.arabicLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 26,
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'اليوم ${_controller.totalDaysElapsed}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 16,
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 30),
                      // Progress indicator
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardTeal,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'تقدم اليوم',
                                  style: TextStyle(
                                    color: AppColors.darkText,
                                    fontSize: 14,
                                    fontFamily: 'Cairo',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$completedCount / $totalGoals',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 14,
                                    fontFamily: 'Cairo',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: totalGoals > 0
                                  ? completedCount / totalGoals
                                  : 0,
                              backgroundColor: AppColors.border,
                              color: AppColors.primary,
                              minHeight: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      ...goals.map((goal) {
                        final isCompleted = _isGoalCompleted(goal.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await _controller.toggleGoal(
                                  goal.id,
                                  !isCompleted,
                                );
                              },
                              icon: Checkbox(
                                value: isCompleted,
                                onChanged: (_) async {
                                  await _controller.toggleGoal(
                                    goal.id,
                                    !isCompleted,
                                  );
                                },
                                activeColor: AppColors.primary,
                                checkColor: AppColors.white,
                                side: BorderSide(
                                  color: AppColors.border,
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              label: Text(
                                goal.title,
                                style: TextStyle(
                                  color: isCompleted
                                      ? AppColors.secondaryText
                                      : AppColors.darkText,
                                  fontSize: 16,
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w600,
                                  decoration: isCompleted
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.darkText,
                                side: BorderSide(
                                  color: AppColors.border,
                                  width: 1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                backgroundColor: isCompleted
                                    ? AppColors.primary.withValues(alpha: 0.05)
                                    : AppColors.lightBackground,
                                alignment: AlignmentDirectional.centerStart,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 0,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 30),
                      // Reminders placeholder
                      // TODO: DayCompletionState (completed/partial/missed) is
                      // computed in toggle_goal_completion_use_case.dart via
                      // calculateDayCompletionState() and stored in
                      // DailyProgress.state, but not yet visually displayed on
                      // this page. Deferred to a future Streak screen (JN-05).
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.sand.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تذكيرات',
                              style: TextStyle(
                                color: AppColors.darkText,
                                fontSize: 16,
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'تذكير: لا تنسَ أهداف اليوم',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 14,
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '// TODO: Real push notifications — separate task, needs lib/core/notifications/ shared infrastructure built first. Placeholder text only for now.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 10,
                                fontFamily: 'Cairo',
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
