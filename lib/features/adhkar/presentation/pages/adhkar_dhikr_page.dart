import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../data/repositories/adhkar_repository_provider.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_session_controller.dart';
import '../state/adhkar_session_store.dart';
import '../utils/adhkar_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../../../../shared/widgets/hafs_text.dart';
import '../widgets/adhkar_counter_dial.dart';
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
    _category = AdhkarRepositoryProvider.instance.getCategory(
      widget.categoryId,
    );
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
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final sheetColors = AppPageColors.of(sheetContext);
        final theme = Theme.of(sheetContext);
        return Container(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
          decoration: BoxDecoration(
            color: sheetColors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: sheetColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: sheetColors.track,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sheetColors.accentSoft,
                ),
                child: Icon(
                  Icons.pause_rounded,
                  size: 30,
                  color: sheetColors.accent,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'الجلسة متوقفة مؤقتًا',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: sheetColors.heading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'تقدّمك محفوظ، ويمكنك المتابعة من حيث توقفت.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  height: 1.7,
                  color: sheetColors.muted,
                ),
              ),
              const SizedBox(height: 22),
              AppPrimaryButton(
                label: 'متابعة الورد',
                icon: Icons.play_arrow_rounded,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: AppOutlineButton(
                  label: 'الخروج إلى الأذكار',
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.go(AppRoutes.adhkar);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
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
        return _buildDhikr(context, category);
      },
    );
  }

  Widget _buildDhikr(BuildContext context, AdhkarCategory category) {
    // go_router reuses this page when only the index changes, so sync the
    // controller while building; otherwise the screen keeps the old dhikr.
    final controller = AdhkarSessionStore.instance.sessionFor(category)
      ..selectDhikr(widget.index, notify: false);

    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);

    return AppPageScaffold(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final dhikr = controller.currentDhikr;
          final totalDhikrs = category.dhikrs.length;
          final currentIndex = controller.currentIndex;

          return Column(
            children: [
              AppTopBar(
                title: category.title,
                onBack: () => appBack(
                  context,
                  fallbackLocation: AppRoutes.adhkarSession(widget.categoryId),
                ),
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
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'الذكر الحالي',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 12,
                            color: colors.muted,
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
                                    ? colors.accent
                                    : i == currentIndex
                                    ? colors.heading
                                    : colors.track,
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
                      title: normalizeUthmaniSukun(dhikr.title),
                      text: normalizeUthmaniSukun(dhikr.text),
                      source: dhikr.source,
                      target: dhikr.targetCount,
                    ),
                    const SizedBox(height: 28),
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
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.7,
                        color: colors.muted,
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
                          child: AppOutlineButton(
                            label: 'السابق',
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
                          child: AppOutlineButton(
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
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: colors.muted,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'يمكنك الخروج: جلستك وتقدمك محفوظان.',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              color: colors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DhikrTextCard extends StatefulWidget {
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
  State<_DhikrTextCard> createState() => _DhikrTextCardState();
}

class _DhikrTextCardState extends State<_DhikrTextCard> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      radius: 20,
      child: Column(
        children: [
          HafsText(
            widget.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              fontSize: 12,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 16),
          HafsText(
            normalizeUthmaniSukun(widget.text),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: theme.textTheme.titleLarge?.copyWith(
              fontFamily: 'QuranUthmani',
              fontSize: 20,
              height: 2.2,
              fontWeight: FontWeight.w400,
              color: colors.heading,
            ),
          ),
          const SizedBox(height: 20),
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 14),
          HafsText(
            widget.source,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 6),
          HafsText(
            'التكرار المطلوب: ${arabicDigits(widget.target)} مرات',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: AppPrimaryButton(
                  label: 'نسخ',
                  icon: Icons.copy_rounded,
                  height: 48,
                  onPressed: _copy,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppOutlineButton(
                  label: 'مشاركة',
                  icon: Icons.share_outlined,
                  height: 48,
                  onPressed: _share,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(
        text: '${normalizeUthmaniSukun(widget.text)}\n\n${widget.source}',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  Future<void> _share() async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: '${normalizeUthmaniSukun(widget.text)}\n\n${widget.source}',
          subject: 'ذكر من الأذكار',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح نافذة المشاركة')));
    }
  }
}
