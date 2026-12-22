import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../widgets/adhkar_unknown_page.dart';

class AdhkarCompletionPage extends StatefulWidget {
  const AdhkarCompletionPage({super.key, required this.categoryId});

  final String categoryId;

  @override
  State<AdhkarCompletionPage> createState() => _AdhkarCompletionPageState();
}

class _AdhkarCompletionPageState extends State<AdhkarCompletionPage> {
  late Future<AdhkarCategory?> _category;

  @override
  void initState() {
    super.initState();
    _category = AdhkarRepositoryProvider.instance.getCategory(
      widget.categoryId,
    );
  }

  @override
  void didUpdateWidget(covariant AdhkarCompletionPage oldWidget) {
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
        return _buildCompletion(context, category);
      },
    );
  }

  Widget _buildCompletion(BuildContext context, AdhkarCategory category) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final controller = AdhkarSessionStore.instance.sessionFor(category);
    final minutes = controller.elapsedMinutes;

    return AppPageScaffold(
      child: Column(
        children: [
          AppTopBar(
            title: category.title,
            onBack: () => appBack(context, fallbackLocation: AppRoutes.adhkar),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                Center(
                  child: Container(
                    width: 112,
                    height: 112,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.accentSoft,
                    ),
                    child: Container(
                      width: 80,
                      height: 80,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.accent,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 44,
                        color: colors.onAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'أتممت ${category.wirdLabel}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 24,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: colors.heading,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'تقبّل الله منك، وبارك في يومك.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    height: 1.7,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        value:
                            '${arabicDigits(controller.completedDhikrCount)}'
                            ' / ${arabicDigits(category.dhikrs.length)}',
                        label: 'أذكار مكتملة',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        value: arabicDigits(controller.totalTaps),
                        label: 'تكرارات الذكر',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'وقت الجلسة: ${arabicDigits(minutes)} '
                              '${minutesUnit(minutes)}',
                              textAlign: TextAlign.start,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.heading,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              category.completionNote,
                              textAlign: TextAlign.start,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                height: 1.6,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      AppIconTile(
                        icon: Icons.schedule_rounded,
                        size: 42,
                        radius: 13,
                        iconSize: 20,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: AppPrimaryButton(
              label: 'العودة إلى الأذكار',
              onPressed: () {
                AdhkarSessionStore.instance.startFresh(category);
                context.go(AppRoutes.adhkar);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: 23,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              color: colors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
