import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_completion_store.dart';
import '../state/adhkar_session_controller.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import '../widgets/adhkar_category_card.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../widgets/adhkar_dhikr_tile.dart';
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
          return const AppPageScaffold(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final category = snapshot.data;
        if (category == null) {
          return AdhkarUnknownPage(
            onBack: () => appBack(context, fallbackLocation: AppRoutes.adhkar),
          );
        }
        return _buildSession(context, category);
      },
    );
  }

  Widget _buildSession(BuildContext context, AdhkarCategory category) {
    final controller = AdhkarSessionStore.instance.sessionFor(category);
    final completionStore = AdhkarCompletionStore.instance;
    final categoryId = widget.categoryId;

    return AppPageScaffold(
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
              AppTopBar(
                title: category.title,
                onBack: () =>
                    appBack(context, fallbackLocation: AppRoutes.adhkar),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    _SessionHeader(category: category),
                    const SizedBox(height: 14),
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
                    _DhikrListHeading(count: category.dhikrs.length),
                    const SizedBox(height: 8),
                    for (var i = 0; i < category.dhikrs.length; i++) ...[
                      AdhkarDhikrTile(
                        dhikr: category.dhikrs[i],
                        count: controller.counts[i],
                        isCurrent: controller.currentIndex == i,
                        isCompleted: completedDhikrs[i],
                        onTap: () =>
                            context.push(AppRoutes.adhkarDhikr(categoryId, i)),
                      ),
                      const SizedBox(height: 8),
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
    );
  }
}

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.category});

  final AdhkarCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIconTile(icon: adhkarCategoryIcon(category.id), size: 56),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                category.sessionTitle,
                textAlign: TextAlign.start,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 24,
                  height: 1.35,
                  fontWeight: FontWeight.w800,
                  color: colors.heading,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                sessionStats(category.dhikrs.length, category.totalRepeats),
                textAlign: TextAlign.start,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  height: 1.6,
                  color: colors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DhikrListHeading extends StatelessWidget {
  const _DhikrListHeading({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return Row(
      children: [
        Text(
          'أذكار الورد',
          style: theme.textTheme.titleSmall?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colors.heading,
          ),
        ),
        const Spacer(),
        Text(
          arabicDigits(count),
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
      ],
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
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final progress = totalRepeats == 0
        ? 0.0
        : (completedRepeats / totalRepeats).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  completedDhikrLabel(completedDhikrs, totalDhikrs),
                  textAlign: TextAlign.start,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 12.5,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: colors.heading,
                  ),
                ),
              ),
              Text(
                '${arabicDigits((progress * 100).round())}٪',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: colors.track),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: progress,
                    child: ColoredBox(color: colors.accent),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            '${arabicDigits(completedRepeats)} من '
            '${arabicDigits(totalRepeats)} تكرارات في الجلسة',
            textAlign: TextAlign.start,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              height: 1.5,
              color: colors.muted,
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
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: .8)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'جلستك محفوظة: تابع من حيث توقفت.',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 10),
          AppPrimaryButton(
            label: 'متابعة الورد',
            icon: Icons.play_arrow_rounded,
            onPressed: () =>
                context.push(AppRoutes.adhkarDhikr(categoryId, resumeIndex)),
          ),
        ],
      ),
    );
  }
}
