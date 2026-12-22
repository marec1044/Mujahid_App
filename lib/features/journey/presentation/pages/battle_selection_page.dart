import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/battle_type.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/battle_type_display.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_cubit.dart';
import '../state/journey_state.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_cubit_scope.dart';
import '../widgets/journey_status_view.dart';

const _darkSurface = Color(0xFF171F1F);
const _darkSurfaceRaised = Color(0xFF1E2828);
const _darkBorder = Color(0xFF2C3837);
const _darkText = Color(0xFFF2F6F5);
const _darkSecondaryText = Color(0xFFB4C2BE);
const _darkMutedText = Color(0xFF8B9B96);

class BattleSelectionPage extends StatefulWidget {
  const BattleSelectionPage({super.key, this.uid, this.repository, this.clock});

  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;

  @override
  State<BattleSelectionPage> createState() => _BattleSelectionPageState();
}

class _BattleSelectionPageState extends State<BattleSelectionPage> {
  BattleType? _selectedBattle;
  bool _starting = false;

  static const List<_BattleOption> _battles = [
    _BattleOption(
      type: BattleType.maintainPrayer,
      icon: Icons.mosque_outlined,
      color: Color(0xFF0B4B4A),
    ),
    _BattleOption(
      type: BattleType.dailyQuran,
      icon: Icons.menu_book_outlined,
      color: Color(0xFF1B5E20),
    ),
    _BattleOption(
      type: BattleType.quitBadHabit,
      icon: Icons.block_outlined,
      color: Color(0xFFC62828),
    ),
    _BattleOption(
      type: BattleType.reduceSocialMedia,
      icon: Icons.phone_android_outlined,
      color: Color(0xFF5C6BC0),
    ),
    _BattleOption(
      type: BattleType.wakeForFajr,
      icon: Icons.wb_twilight_outlined,
      color: Color(0xFFE65100),
    ),
    _BattleOption(
      type: BattleType.morningEveningAdhkar,
      icon: Icons.auto_awesome_outlined,
      color: Color(0xFF455A64),
    ),
    _BattleOption(
      type: BattleType.stopWastingTime,
      icon: Icons.timer_outlined,
      color: Color(0xFF6A1B9A),
    ),
    _BattleOption(
      type: BattleType.followSunnah,
      icon: Icons.favorite_outline,
      color: Color(0xFFAD1457),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return JourneyCubitScope(
      uid: widget.uid,
      repository: widget.repository,
      clock: widget.clock,
      builder: (context) => BlocBuilder<JourneyCubit, JourneyState>(
        builder: (context, state) {
          if (state is JourneyError) {
            return _errorScaffold(context, state.message);
          }
          return _selectionScaffold(context);
        },
      ),
    );
  }

  Widget _selectionScaffold(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              JourneyCompactHeader(
                title: 'أريد أن...',
                subtitle: 'اختر الخطوة التي تريد البدء بها',
                showBackButton: true,
                onBackPressed: () => _back(context),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: GridView.builder(
                    padding: const EdgeInsets.only(bottom: 18),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.38,
                        ),
                    itemCount: _battles.length,
                    itemBuilder: (context, index) {
                      final battle = _battles[index];
                      final isSelected = _selectedBattle == battle.type;

                      return _BattleCard(
                        option: battle,
                        isSelected: isSelected,
                        onTap: () {
                          setState(() {
                            _selectedBattle = battle.type;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _selectedBattle == null || _starting
                        ? null
                        : () => _startJourney(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedBattle == null
                          ? (isDark ? _darkSurfaceRaised : AppColors.border)
                          : AppColors.primary,
                      foregroundColor: _selectedBattle == null
                          ? (isDark ? _darkMutedText : AppColors.secondaryText)
                          : AppColors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      disabledBackgroundColor: isDark
                          ? _darkSurfaceRaised
                          : AppColors.border,
                      disabledForegroundColor: isDark
                          ? _darkMutedText
                          : AppColors.secondaryText,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _starting
                              ? 'جارٍ البدء...'
                              : _selectedBattle == null
                              ? 'اختر معركة للبدء'
                              : 'ابدأ رحلتي',
                          style: const TextStyle(
                            fontSize: 16,
                            fontFamily: 'IBMPlexSansArabic',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Directionality(
                          textDirection: TextDirection.ltr,
                          child: Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorScaffold(BuildContext context, String message) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              JourneyCompactHeader(
                title: 'أريد أن...',
                subtitle: 'اختر الخطوة التي تريد البدء بها',
                showBackButton: true,
                onBackPressed: () => _back(context),
              ),
              Expanded(
                child: JourneyStatusView(
                  icon: Icons.cloud_off_rounded,
                  title: 'تعذّر تحميل المعركة',
                  message: message,
                  actionLabel: 'حاول مرة أخرى',
                  onAction: () => context.read<JourneyCubit>().retry(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.journey);
    }
  }

  Future<void> _startJourney(BuildContext context) async {
    final battle = _selectedBattle;
    if (battle == null || _starting) return;
    setState(() => _starting = true);
    final cubit = context.read<JourneyCubit>();
    await cubit.startJourney(battle);
    if (!mounted) return;
    setState(() => _starting = false);
    if (cubit.state is! JourneyError && context.mounted) {
      context.go(AppRoutes.journeyHome);
    }
  }
}

class _BattleOption {
  final BattleType type;
  final IconData icon;
  final Color color;

  const _BattleOption({
    required this.type,
    required this.icon,
    required this.color,
  });

  String get label => type.arabicLabel;
  String get subtitle => type.arabicSubtitle;
}

class _BattleCard extends StatelessWidget {
  final _BattleOption option;
  final bool isSelected;
  final VoidCallback onTap;

  const _BattleCard({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withValues(alpha: 0.96)
            : (isDark ? _darkSurface : AppColors.white.withValues(alpha: 0.86)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected
              ? AppColors.gold.withValues(alpha: isDark ? 0.55 : 0.75)
              : (isDark
                    ? _darkBorder
                    : AppColors.border.withValues(alpha: 0.45)),
          width: isSelected ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.24)
                : Colors.transparent,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.white.withValues(alpha: 0.12)
                        : (isDark
                              ? _darkSurfaceRaised
                              : AppColors.primary.withValues(alpha: 0.045)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.gold.withValues(alpha: 0.35)
                          : (isDark
                                ? _darkBorder
                                : AppColors.border.withValues(alpha: 0.38)),
                    ),
                  ),
                  child: Icon(
                    option.icon,
                    color: isSelected
                        ? AppColors.gold
                        : (isDark ? _darkSecondaryText : option.color),
                    size: 19,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  option.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.white
                        : (isDark ? _darkText : AppColors.darkText),
                    fontSize: 12.5,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  option.subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.white.withValues(alpha: 0.76)
                        : (isDark
                              ? _darkSecondaryText
                              : AppColors.secondaryText),
                    fontSize: 10,
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: 18,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
