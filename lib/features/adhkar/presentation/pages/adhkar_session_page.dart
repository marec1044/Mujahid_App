import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_completion_store.dart';
import '../state/adhkar_session_controller.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_buttons.dart';
import '../widgets/adhkar_category_card.dart';
import '../widgets/adhkar_dhikr_tile.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';
import '../widgets/adhkar_unknown_page.dart';

class AdhkarSessionPage extends StatefulWidget {
  const AdhkarSessionPage({super.key, required this.categoryId});

  final String categoryId;

  @override
  State<AdhkarSessionPage> createState() => _AdhkarSessionPageState();
}

class _AdhkarSessionPageState extends State<AdhkarSessionPage> {
  late Future<AdhkarCategory?> _category;

  @override
  void initState() {
    super.initState();
    _category = AdhkarRepositoryProvider.instance.getCategory(
      widget.categoryId,
    );
  }

  @override
  void didUpdateWidget(covariant AdhkarSessionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _category = AdhkarRepositoryProvider.instance.getCategory(
        widget.categoryId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdhkarCategory?>(
      future: _category,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: WorshipBackground(
              child: SafeArea(
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          );
        }

        final category = snapshot.data;
        if (category == null) {
          return AdhkarUnknownPage(
            onBack: () => context.go(AppRoutes.adhkar),
          );
        }
        return _buildSession(context, category);
      },
    );
  }

  Widget _buildSession(BuildContext context, AdhkarCategory category) {
    final palette = WorshipPalette.of(context);
    final controller = AdhkarSessionStore.instance.sessionFor(category);
    final completionStore = AdhkarCompletionStore.instance;
    final categoryId = widget.categoryId;

    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([controller, completionStore]),
            builder: (context, _) {
              final completedDhikrs = [
                for (var i = 0; i < category.dhikrs.length; i++)
                  controller.isDhikrComplete(i) ||
                      completionStore.isCompleted(category.dhikrs[i].id),
              ];
              final completedDhikrCount = completedDhikrs
                  .where((completed) => completed)
                  .length;

              return Column(
                children: [
                  WorshipTopBar(
                    title: category.title,
                    onBack: () => context.go(AppRoutes.adhkar),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                      children: [
                        const SizedBox(height: 26),
                        Center(
                          child: Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  palette.goldSoft.withValues(alpha: 0.45),
                                  palette.goldSoft.withValues(alpha: 0),
                                ],
                              ),
                            ),
                            child: Icon(
                              adhkarCategoryIcon(category.id),
                              color: palette.gold,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          category.sessionTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 25,
                            height: 1.45,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          sessionStats(
                            category.dhikrs.length,
                            category.totalRepeats,
                            category.estimatedMinutes,
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            height: 1.6,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _SessionProgressCard(
                          completedDhikrs: completedDhikrCount,
                          totalDhikrs: category.dhikrs.length,
                          completedRepeats: _completedRepeats(
                            category,
                            controller,
                            completedDhikrs,
                          ),
                          totalRepeats: category.totalRepeats,
                        ),
                        const SizedBox(height: 16),
                        for (var i = 0; i < category.dhikrs.length; i++) ...[
                          AdhkarDhikrTile(
                            dhikr: category.dhikrs[i],
                            count: controller.counts[i],
                            isCurrent: controller.currentIndex == i,
                            isCompleted: completedDhikrs[i],
                            onTap: () => context.go(
                              AppRoutes.adhkarDhikr(categoryId, i),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                  _SessionFooter(
                    categoryId: categoryId,
                    resumeIndex: _resumeIndex(controller, completedDhikrs),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

int _completedRepeats(
  AdhkarCategory category,
  AdhkarSessionController controller,
  List<bool> completedDhikrs,
) {
  var total = 0;
  for (var i = 0; i < category.dhikrs.length; i++) {
    final target = category.dhikrs[i].targetCount;
    if (completedDhikrs[i]) {
      total += target;
      continue;
    }
    final count = controller.counts[i];
    total += count > target ? target : count;
  }
  return total;
}

int _resumeIndex(
  AdhkarSessionController controller,
  List<bool> completedDhikrs,
) {
  final current = controller.currentIndex;
  if (!completedDhikrs[current]) return current;

  for (var i = current + 1; i < completedDhikrs.length; i++) {
    if (!completedDhikrs[i]) return i;
  }
  for (var i = 0; i < completedDhikrs.length; i++) {
    if (!completedDhikrs[i]) return i;
  }
  return 0;
}

class _SessionProgressCard extends StatelessWidget {
  const _SessionProgressCard({
    required this.completedDhikrs,
    required this.totalDhikrs,
    required this.completedRepeats,
    required this.totalRepeats,
  });

  final int completedDhikrs;
  final int totalDhikrs;
  final int completedRepeats;
  final int totalRepeats;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final progress = totalRepeats == 0
        ? 0.0
        : (completedRepeats / totalRepeats).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            completedDhikrLabel(completedDhikrs, totalDhikrs),
            textAlign: TextAlign.start,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: palette.track),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: progress,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [palette.goldSoft, palette.gold],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${arabicDigits(completedRepeats)} من '
            '${arabicDigits(totalRepeats)} تكرارات في الجلسة',
            textAlign: TextAlign.start,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              height: 1.5,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionFooter extends StatelessWidget {
  const _SessionFooter({required this.categoryId, required this.resumeIndex});

  final String categoryId;
  final int resumeIndex;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.92),
        border: Border(
          top: BorderSide(color: palette.border.withValues(alpha: 0.65)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'جلستك محفوظة: تابع من حيث توقفت.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 8),
          WorshipPrimaryButton(
            label: 'متابعة الورد',
            icon: Icons.play_arrow_rounded,
            onPressed: () =>
                context.go(AppRoutes.adhkarDhikr(categoryId, resumeIndex)),
          ),
          const SizedBox(height: 10),
          WorshipOrnament(),
        ],
      ),
    );
  }
}
