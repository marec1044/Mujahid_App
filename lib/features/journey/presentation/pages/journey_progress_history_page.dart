import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/shared/navigation/app_back_navigation.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../di/journey_cubit_factory.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/entities/journey.dart';
import '../../domain/repositories/journey_repository.dart';
import '../../domain/services/battle_type_display.dart';
import '../../domain/services/journey_derived.dart';
import '../state/journey_state.dart';
import '../utils/journey_arabic_date.dart';
import '../widgets/journey_background.dart';
import '../widgets/journey_compact_header.dart';
import '../widgets/journey_status_view.dart';

class JourneyProgressHistoryPage extends StatefulWidget {
  const JourneyProgressHistoryPage({
    super.key,
    this.uid,
    this.repository,
    this.clock,
  });

  final String? uid;
  final JourneyRepository? repository;
  final JourneyClock? clock;

  @override
  State<JourneyProgressHistoryPage> createState() =>
      _JourneyProgressHistoryPageState();
}

class _JourneyProgressHistoryPageState
    extends State<JourneyProgressHistoryPage> {
  JourneyRepository? _repository;
  String? _error;

  @override
  void initState() {
    super.initState();
    _resolveRepository();
  }

  @override
  void didUpdateWidget(covariant JourneyProgressHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.uid != widget.uid) {
      _resolveRepository();
    }
  }

  void _resolveRepository() {
    final uid = widget.uid ?? JourneyCubitFactory.resolveUid();
    _error = null;
    _repository = null;
    if (widget.repository != null) {
      _repository = widget.repository;
    } else if (uid != null) {
      _repository = JourneyCubitFactory.repositoryFor(uid, clock: widget.clock);
    } else {
      _error = 'تعذّر الوصول إلى حسابك. سجّل الدخول من جديد للمتابعة.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JourneyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              JourneyCompactHeader(
                title: 'كل تقدمي',
                subtitle: 'سجل أيامك في رحلتك',
                showBackButton: true,
                onBackPressed: () =>
                    appBack(context, fallbackLocation: AppRoutes.journeyHome),
              ),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final repository = _repository;
    if (_error != null) {
      return JourneyStatusView(
        icon: Icons.cloud_off_rounded,
        title: 'تعذّر عرض سجلك',
        message: _error!,
        actionLabel: 'اختر معركتك الأولى',
        onAction: () => context.push(AppRoutes.battleSelection),
      );
    }
    if (repository == null) {
      return const JourneyStatusView(
        loading: true,
        icon: Icons.hourglass_empty_rounded,
        title: 'نحضّر سجلك',
        message: 'لحظات وتظهر رحلاتك هنا.',
      );
    }

    return StreamBuilder<List<Journey>>(
      stream: repository.watchJourneys(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const JourneyStatusView(
            icon: Icons.cloud_off_rounded,
            title: 'تعذّر عرض سجلك',
            message: 'حاول مرة أخرى بعد لحظات.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const JourneyStatusView(
            loading: true,
            icon: Icons.hourglass_empty_rounded,
            title: 'نحضّر سجلك',
            message: 'لحظات وتظهر رحلاتك هنا.',
          );
        }

        final journeys = snapshot.data ?? const <Journey>[];
        if (journeys.isEmpty) {
          return JourneyStatusView(
            icon: Icons.explore_outlined,
            title: 'لا يوجد تقدم مسجل بعد.',
            message: 'ابدأ رحلتك بخطوة واضحة، وسيظهر هنا سجل أيامك.',
            actionLabel: 'اختر معركتك الأولى',
            onAction: () => context.push(AppRoutes.battleSelection),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          itemCount: journeys.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final journey = journeys[index];
            if (journey.isActive) {
              return _ActiveJourneyHistory(
                journey: journey,
                repository: repository,
                clock: widget.clock ?? DateTime.now,
              );
            }
            return _JourneyHistoryCard(
              journey: journey,
              repository: repository,
              clock: widget.clock ?? DateTime.now,
            );
          },
        );
      },
    );
  }
}

class _ActiveJourneyHistory extends StatelessWidget {
  const _ActiveJourneyHistory({
    required this.journey,
    required this.repository,
    required this.clock,
  });

  final Journey journey;
  final JourneyRepository repository;
  final JourneyClock clock;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DayAnswer>>(
      stream: repository.watchDayAnswers(journey.id),
      builder: (context, snapshot) {
        final data = JourneyData.from(
          journey: journey,
          answers: snapshot.data ?? const <DayAnswer>[],
          clock: clock,
        );
        if (data.days.isEmpty) {
          return const JourneyStatusView(
            icon: Icons.hourglass_empty_rounded,
            title: 'لا يوجد تقدم مسجل بعد.',
            message: 'سيظهر هنا سجل أيامك بعد أول يوم في رحلتك.',
          );
        }
        final ordered = List<JourneyDayEntry>.of(data.days)
          ..sort((a, b) => b.dayNumber.compareTo(a.dayNumber));
        return Column(
          children: [
            for (final day in ordered) ...[
              _HistoryRow(day: day),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.day});

  final JourneyDayEntry day;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (label, color, background, icon) = switch (day.state) {
      JourneyDayState.completed => (
        'مكتمل',
        AppColors.success,
        AppColors.success.withValues(alpha: isDark ? 0.18 : 0.12),
        Icons.check_rounded,
      ),
      JourneyDayState.missed => (
        'لم يكتمل',
        scheme.onSurface.withValues(alpha: 0.62),
        isDark
            ? AppColors.white.withValues(alpha: 0.08)
            : AppColors.border.withValues(alpha: 0.35),
        Icons.remove_rounded,
      ),
      JourneyDayState.pending => (
        'بانتظار تسجيلك',
        isDark ? AppColors.gold : const Color(0xFF8A6A00),
        AppColors.gold.withValues(alpha: isDark ? 0.16 : 0.14),
        Icons.more_horiz_rounded,
      ),
      JourneyDayState.future => (
        'قادم',
        scheme.onSurface.withValues(alpha: 0.62),
        isDark
            ? AppColors.white.withValues(alpha: 0.08)
            : AppColors.border.withValues(alpha: 0.35),
        Icons.schedule_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.cardTeal.withValues(alpha: 0.72)
            : AppColors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? AppColors.white.withValues(alpha: 0.08)
              : AppColors.border.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.gold.withValues(alpha: 0.10)
                  : AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${day.dayNumber}',
              style: TextStyle(
                color: isDark ? AppColors.gold : AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اليوم ${day.dayNumber}',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  journeyArabicDate(day.date),
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.68),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JourneyHistoryCard extends StatelessWidget {
  const _JourneyHistoryCard({
    required this.journey,
    required this.repository,
    required this.clock,
  });

  final Journey journey;
  final JourneyRepository repository;
  final JourneyClock clock;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DayAnswer>>(
      stream: repository.watchDayAnswers(journey.id),
      builder: (context, snapshot) {
        final answers = snapshot.data ?? const <DayAnswer>[];
        final data = JourneyData.from(
          journey: journey,
          answers: answers,
          clock: journey.endedAt == null ? clock : () => journey.endedAt!,
        );
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Card(
          margin: EdgeInsets.zero,
          color: isDark ? const Color(0xFF171F1F) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: isDark
                  ? const Color(0xFF2C3837)
                  : AppColors.primary.withValues(alpha: 0.10),
            ),
          ),
          child: ExpansionTile(
            initiallyExpanded: journey.isActive,
            title: Text(
              journey.battleType.arabicLabel,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(
              '${journeyArabicDate(journey.startDate)}${journey.isActive ? ' • جارية' : ' • انتهت'}',
              style: const TextStyle(fontFamily: 'IBMPlexSansArabic'),
            ),
            trailing: Text(
              '${data.totalCompletedDays} من ${data.progressTotalDays}',
              style: TextStyle(
                color: isDark ? const Color(0xFFB4C2BE) : AppColors.primary,
                fontFamily: 'IBMPlexSansArabic',
                fontWeight: FontWeight.w700,
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('البداية: ${journeyArabicDate(journey.startDate)}'),
              ),
              const SizedBox(height: 10),
              _HistoryDays(days: data.days),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryDays extends StatelessWidget {
  const _HistoryDays({required this.days});

  final List<JourneyDayEntry> days;

  @override
  Widget build(BuildContext context) {
    final ordered = List<JourneyDayEntry>.of(days)
      ..sort((a, b) => b.dayNumber.compareTo(a.dayNumber));
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final day in ordered.take(30))
          Semantics(
            label: 'اليوم ${day.dayNumber}',
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (day.state) {
                  JourneyDayState.completed => AppColors.success,
                  JourneyDayState.missed => Colors.grey,
                  JourneyDayState.pending => AppColors.gold,
                  JourneyDayState.future => Colors.transparent,
                },
                border: day.state == JourneyDayState.future
                    ? Border.all(color: Colors.grey)
                    : null,
              ),
              child: Text(
                '${day.dayNumber}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}
