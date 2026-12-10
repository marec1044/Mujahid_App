import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/local/adhkar_catalog.dart';
import '../state/adhkar_session_store.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import '../widgets/adhkar_category_card.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_skyline.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';

class AdhkarCategoriesPage extends StatelessWidget {
  const AdhkarCategoriesPage({super.key});

  void _handleBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: Column(
            children: [
              WorshipTopBar(
                title: 'الأذكار',
                onBack: () => _handleBack(context),
              ),
              Expanded(
                child: ListView(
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
                    for (final category in AdhkarCatalog.categories) ...[
                      AdhkarCategoryCard(
                        category: category,
                        onTap: () {
                          AdhkarSessionStore.instance.ensureActive(category.id);
                          context.go(AppRoutes.adhkarSession(category.id));
                        },
                      ),
                      const SizedBox(height: 14),
                    ],
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WorshipSkyline(height: 88),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: WorshipOrnament(),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}
