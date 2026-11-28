import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/services/battle_type_display.dart';
import '../../domain/use_cases/get_active_journey_use_case.dart';
import '../../domain/use_cases/get_journey_stats_use_case.dart';
import '../../domain/use_cases/get_progress_history_use_case.dart';
import '../../domain/use_cases/get_today_progress_use_case.dart';
import '../../domain/use_cases/start_journey_use_case.dart';
import '../../domain/use_cases/toggle_goal_completion_use_case.dart';
import '../../domain/use_cases/watch_active_journey_use_case.dart';
import '../../data/repositories/journey_repository_impl.dart';
import '../controllers/journey_controller.dart';

class BattleSelectionPage extends StatefulWidget {
  const BattleSelectionPage({super.key});

  @override
  State<BattleSelectionPage> createState() => _BattleSelectionPageState();
}

class _BattleSelectionPageState extends State<BattleSelectionPage> {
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

  BattleType? _selectedBattle;

  @override
  void initState() {
    super.initState();
    _loadActiveJourney();
  }

  Future<void> _loadActiveJourney() async {
    await _controller.loadActiveJourney();
    if (!mounted) return;
    if (_controller.activeJourney != null) {
      context.go(AppRoutes.home);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
              Text(
                'أريد أن...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 30,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'اختر الخطوة التي تريد العمل عليها',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 16,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 36),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_controller.errorMessage != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _controller.errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 14,
                                    fontFamily: 'Cairo',
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                      Expanded(
                        child: _controller.isLoading
                            ? const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : ListView.builder(
                                itemCount: BattleType.values.length,
                                itemBuilder: (context, index) {
                                  final type = BattleType.values[index];
                                  final isSelected = _selectedBattle == type;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: SizedBox(
                                      width: double.infinity,
                                      height: 56,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          setState(() => _selectedBattle = type);
                                          await _controller.startJourney(type);
                                          if (!mounted) return;
                                          if (_controller.activeJourney != null) {
                                            // Navigate to the journey home
                                            // screen after starting a journey.
                                            WidgetsBinding.instance.addPostFrameCallback(
                                              (_) {
                                                if (mounted) {
                                                  context.go(AppRoutes.journeyHome);
                                                }
                                              },
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.play_circle_outline,
                                          color: AppColors.primary,
                                          size: 24,
                                        ),
                                        label: Row(
                                          mainAxisAlignment: MainAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    type.arabicLabel,
                                                    style: TextStyle(
                                                      color: isSelected
                                                          ? AppColors.primary
                                                          : AppColors.darkText,
                                                      fontSize: 16,
                                                      fontFamily: 'Cairo',
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    type.arabicSubtitle,
                                                    style: TextStyle(
                                                      color: AppColors.secondaryText,
                                                      fontSize: 12,
                                                      fontFamily: 'Cairo',
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isSelected)
                                              const Icon(
                                                Icons.check_circle,
                                                color: AppColors.primary,
                                                size: 20,
                                              ),
                                          ],
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.primary,
                                          side: BorderSide(
                                            color: isSelected
                                                ? AppColors.primary
                                                : AppColors.border,
                                            width: isSelected ? 2 : 1.5,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          backgroundColor: isSelected
                                              ? AppColors.primary.withValues(alpha: 0.05)
                                              : AppColors.lightBackground,
                                        ),
                                      ),
                                    ),
                                  );
                                },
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
