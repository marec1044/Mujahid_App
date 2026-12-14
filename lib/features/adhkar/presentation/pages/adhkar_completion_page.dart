import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_buttons.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_skyline.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';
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
        return _buildCompletion(context, category);
      },
    );
  }

  Widget _buildCompletion(BuildContext context, AdhkarCategory category) {
    final palette = WorshipPalette.of(context);
    final controller = AdhkarSessionStore.instance.sessionFor(category);
    final minutes = controller.elapsedMinutes;

    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: Column(
            children: [
              WorshipTopBar(
                title: category.title,
                onBack: () => context.go(AppRoutes.adhkar),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  children: [
                    const SizedBox(height: 26),
                    Center(
                      child: Container(
                        width: 132,
                        height: 132,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.gold.withValues(alpha: 0.55),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: palette.gold.withValues(alpha: 0.14),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.button,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 52,
                            color: palette.gold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'أتممت ${category.wirdLabel}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 24,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'تقبّل الله منك، وبارك في يومك.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        height: 1.7,
                        color: palette.muted,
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
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: palette.border),
                      ),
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
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: palette.heading,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  category.completionNote,
                                  textAlign: TextAlign.start,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11,
                                    height: 1.6,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.iconBackground,
                              border: Border.all(
                                color: palette.goldSoft.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Icon(
                              Icons.schedule_rounded,
                              size: 19,
                              color: palette.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const WorshipSkyline(height: 80),
                    const SizedBox(height: 16),
                    WorshipPrimaryButton(
                      label: 'العودة إلى الأذكار',
                      onPressed: () {
                        AdhkarSessionStore.instance.startFresh(category);
                        context.go(AppRoutes.adhkar);
                      },
                    ),
                    const SizedBox(height: 14),
                    const WorshipOrnament(),
                  ],
                ),
              ),
            ],
          ),
        ),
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
    final palette = WorshipPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 23,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}
