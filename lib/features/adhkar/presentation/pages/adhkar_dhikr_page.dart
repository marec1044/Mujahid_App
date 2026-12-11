import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_controller.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_buttons.dart';
import '../widgets/adhkar_counter_dial.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';
import '../widgets/adhkar_unknown_page.dart';

class AdhkarDhikrPage extends StatefulWidget {
  const AdhkarDhikrPage({
    super.key,
    required this.categoryId,
    required this.index,
  });

  final String categoryId;
  final int index;

  @override
  State<AdhkarDhikrPage> createState() => _AdhkarDhikrPageState();
}

class _AdhkarDhikrPageState extends State<AdhkarDhikrPage> {
  late Future<AdhkarCategory?> _category;
  bool _advancing = false;

  @override
  void initState() {
    super.initState();
    _category = AdhkarRepositoryProvider.instance.getCategory(widget.categoryId);
  }

  @override
  void didUpdateWidget(covariant AdhkarDhikrPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _category = AdhkarRepositoryProvider.instance.getCategory(
        widget.categoryId,
      );
    }
    if (oldWidget.categoryId == widget.categoryId &&
        oldWidget.index == widget.index) {
      return;
    }
    _advancing = false;
  }

  Future<void> _handleTap(AdhkarSessionController controller) async {
    if (_advancing) return;
    final result = controller.tap();

    if (result == AdhkarTapResult.ignored ||
        result == AdhkarTapResult.counted) {
      return;
    }

    setState(() => _advancing = true);
    await Future<void>.delayed(
      Duration(
        milliseconds: result == AdhkarTapResult.sessionCompleted ? 950 : 800,
      ),
    );
    if (!mounted) return;

    if (result == AdhkarTapResult.sessionCompleted) {
      context.go(AppRoutes.adhkarComplete(widget.categoryId));
      return;
    }

    final nextIndex = controller.nextIncompleteIndex();
    if (nextIndex == null) {
      context.go(AppRoutes.adhkarComplete(widget.categoryId));
    } else {
      context.go(AppRoutes.adhkarDhikr(widget.categoryId, nextIndex));
    }
  }

  void _goPrevious(AdhkarSessionController controller) {
    if (controller.currentIndex > 0) {
      context.go(
        AppRoutes.adhkarDhikr(widget.categoryId, controller.currentIndex - 1),
      );
    } else {
      context.go(AppRoutes.adhkarSession(widget.categoryId));
    }
  }

  Future<void> _showPauseSheet() async {
    final palette = WorshipPalette.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: palette.track,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 20),
            Icon(
              Icons.pause_circle_outline_rounded,
              size: 46,
              color: palette.gold,
            ),
            const SizedBox(height: 10),
            Text(
              'الجلسة متوقفة مؤقتًا',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'تقدّمك محفوظ، ويمكنك المتابعة من حيث توقفت.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                height: 1.7,
                color: palette.muted,
              ),
            ),
            const SizedBox(height: 22),
            WorshipPrimaryButton(
              label: 'متابعة الورد',
              icon: Icons.play_arrow_rounded,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: WorshipOutlineButton(
                label: 'الخروج إلى الأذكار',
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  context.go(AppRoutes.adhkar);
                },
              ),
            ),
          ],
        ),
      ),
    );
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
        return _buildDhikr(context, category);
      },
    );
  }

  Widget _buildDhikr(BuildContext context, AdhkarCategory category) {
    // go_router reuses this page when only the index changes, so sync the
    // controller while building; otherwise the screen keeps the old dhikr.
    final controller = AdhkarSessionStore.instance.sessionFor(category)
      ..selectDhikr(widget.index, notify: false);

    final palette = WorshipPalette.of(context);

    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final dhikr = controller.currentDhikr;
              final totalDhikrs = category.dhikrs.length;
              final currentIndex = controller.currentIndex;

              return Column(
                children: [
                  WorshipTopBar(
                    title: category.title,
                    onBack: () =>
                        context.go(AppRoutes.adhkarSession(widget.categoryId)),
                    onClose: () => context.go(AppRoutes.adhkar),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              '${arabicDigits(currentIndex + 1)} من '
                              '${arabicDigits(totalDhikrs)}',
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                color: palette.muted,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'الذكر الحالي',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (var i = 0; i < totalDhikrs; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              Expanded(
                                child: Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: controller.isDhikrComplete(i)
                                        ? palette.gold
                                        : i == currentIndex
                                        ? palette.heading
                                        : palette.track,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                      children: [
                        _DhikrTextCard(
                          title: dhikr.title,
                          text: dhikr.text,
                          source: dhikr.source,
                          target: dhikr.targetCount,
                        ),
                        const SizedBox(height: 30),
                        Center(
                          child: AdhkarCounterDial(
                            count: controller.currentCount,
                            target: dhikr.targetCount,
                            enabled: !_advancing,
                            onTap: () => _handleTap(controller),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          dhikr.targetCount == 1
                              ? 'بعد الضغط تنتقل تلقائيًا إلى الذكر التالي.'
                              : 'بعد إتمام التكرارات تنتقل تلقائيًا إلى الذكر التالي.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            height: 1.7,
                            color: palette.muted,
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
                        Row(
                          children: [
                            Expanded(
                              child: WorshipOutlineButton(
                                label: 'السابق',
                                iconAtStart: true,
                                iconWidget: const Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                  ),
                                ),
                                onPressed: () => _goPrevious(controller),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: WorshipOutlineButton(
                                label: 'إيقاف مؤقت',
                                icon: Icons.pause_rounded,
                                onPressed: _showPauseSheet,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: palette.muted,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'يمكنك الخروج: جلستك وتقدمك محفوظان.',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        WorshipOrnament(),
                      ],
                    ),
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

class _DhikrTextCard extends StatelessWidget {
  const _DhikrTextCard({
    required this.title,
    required this.text,
    required this.source,
    required this.target,
  });

  final String title;
  final String text;
  final String source;
  final int target;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 24,
              height: 2,
              fontWeight: FontWeight.w600,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            source,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'التكرار المطلوب: ${arabicDigits(target)} مرات',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.heading,
            ),
          ),
        ],
      ),
    );
  }
}
