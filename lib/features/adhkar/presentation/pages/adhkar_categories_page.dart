import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_store.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import '../widgets/adhkar_category_card.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_skyline.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';

class AdhkarCategoriesPage extends StatefulWidget {
  const AdhkarCategoriesPage({super.key});

  @override
  State<AdhkarCategoriesPage> createState() => _AdhkarCategoriesPageState();
}

class _AdhkarCategoriesPageState extends State<AdhkarCategoriesPage> {
  late final Future<List<AdhkarCategory>> _categories =
      AdhkarRepositoryProvider.instance.getCategories();

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: FutureBuilder<List<AdhkarCategory>>(
            future: _categories,
            builder: (context, snapshot) {
              final categories = snapshot.data ?? const <AdhkarCategory>[];
              return Column(
                children: [
                  WorshipTopBar(
                    title: 'الأذكار',
                    onBack: () => _handleBack(context),
                  ),
                  Expanded(
                    child: snapshot.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : _buildList(context, categories),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const WorshipSkyline(height: 88),
                  ),
                  const SizedBox(height: 6),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: WorshipOrnament(),
                  ),
                  const SizedBox(height: 14),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, List<AdhkarCategory> categories) {
    final palette = WorshipPalette.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
      children: [
        const SizedBox(height: 12),
        Text(
          'ألا بذكر الله تطمئن القلوب',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 27,
            height: 1.45,
            fontWeight: FontWeight.w800,
            color: palette.heading,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اختَر وردك، واجعل للذكر وقتًا في يومك.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            height: 1.6,
            color: palette.muted,
          ),
        ),
        const SizedBox(height: 24),
        for (final category in categories) ...[
          AdhkarCategoryCard(
            category: category,
            onTap: () {
              AdhkarSessionStore.instance.ensureActive(category);
              context.go(AppRoutes.adhkarSession(category.id));
            },
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
      ],
    );
  }
}
