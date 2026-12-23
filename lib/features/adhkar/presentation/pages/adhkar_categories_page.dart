import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/utils/arabic_digits.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_store.dart';
import '../widgets/adhkar_category_card.dart';
import '../../../../shared/widgets/app_page_chrome.dart';

class AdhkarCategoriesPage extends StatefulWidget {
  const AdhkarCategoriesPage({super.key});

  @override
  State<AdhkarCategoriesPage> createState() => _AdhkarCategoriesPageState();
}

class _AdhkarCategoriesPageState extends State<AdhkarCategoriesPage> {
  late final Future<List<AdhkarCategory>> _categories = AdhkarRepositoryProvider
      .instance
      .getCategories();

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      child: FutureBuilder<List<AdhkarCategory>>(
        future: _categories,
        builder: (context, snapshot) {
          final categories = snapshot.data ?? const <AdhkarCategory>[];
          return Column(
            children: [
              AppTopBar(title: 'الأذكار', onBack: () => _handleBack(context)),
              Expanded(
                child: snapshot.connectionState != ConnectionState.done
                    ? const Center(child: CircularProgressIndicator())
                    : snapshot.hasError
                    ? _ErrorState()
                    : _buildList(context, categories),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, List<AdhkarCategory> categories) {
    final totalDhikrs = categories.fold<int>(
      0,
      (total, category) => total + category.dhikrs.length,
    );
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          'أذكارك اليومية',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: colors.heading,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'اختر وردك وابدأ بهدوء، خطوة خطوة.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.muted,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '${arabicDigits(totalDhikrs)} أذكار في ${arabicDigits(categories.length)} فئة',
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 18),
        for (final category in categories) ...[
          AdhkarCategoryCard(
            category: category,
            onTap: () {
              AdhkarSessionStore.instance.ensureActive(category);
              context.push(AppRoutes.adhkarSession(category.id));
            },
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconTile(icon: Icons.menu_book_outlined, size: 56, radius: 18),
            const SizedBox(height: 14),
            Text(
              'تعذّر تحميل الأذكار',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.heading,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'حاول مرة أخرى بعد قليل.',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
