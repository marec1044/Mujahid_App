import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/utils/arabic_digits.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../../../../shared/widgets/hafs_text.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../data/repositories/hadith_repository_provider.dart';
import '../../domain/entities/hadith.dart';

/// Page that displays the Hadith collection with search and pagination.
class HadithCollectionPage extends StatefulWidget {
  const HadithCollectionPage({super.key});

  @override
  State<HadithCollectionPage> createState() => _HadithCollectionPageState();
}

class _HadithCollectionPageState extends State<HadithCollectionPage> {
  late Future<void> _loadFuture;
  late Future<int> _countFuture;
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  List<Hadith> _hadiths = [];
  String _query = '';
  static const _pageSize = 20;
  bool _hasMore = true;
  bool _loadingMore = false;
  int _searchVersion = 0;

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _loadFuture = _refresh();
    _countFuture = _loadCount();
  }

  Future<int> _loadCount() async {
    final repo = await HadithRepositoryProvider.instance;
    return repo.getCount();
  }

  Future<void> _refresh() async {
    final version = ++_searchVersion;
    final query = _query;
    final repo = await HadithRepositoryProvider.instance;
    final list = await repo.search(query, limit: _pageSize);
    if (!mounted || version != _searchVersion) return;
    setState(() {
      _hadiths = list;
      _hasMore = list.length == _pageSize;
      _loadingMore = false;
    });
  }

  void _retry() {
    setState(() {
      _loadFuture = _refresh();
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    setState(() {
      _query = value;
      _loadingMore = false;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() {
        _loadFuture = _refresh();
      });
    });
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _loadingMore) return;
    final version = _searchVersion;
    setState(() => _loadingMore = true);
    final query = _query;
    try {
      final repo = await HadithRepositoryProvider.instance;
      final list = await repo.search(
        query,
        limit: _pageSize,
        offset: _hadiths.length,
      );
      if (!mounted) return;
      if (version != _searchVersion || _query != query) {
        setState(() => _loadingMore = false);
        return;
      }
      setState(() {
        _hadiths = [..._hadiths, ...list];
        _hasMore = list.length == _pageSize;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تحميل المزيد من الأحاديث')),
      );
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);

    return AppPageScaffold(
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: null,
        onDestinationSelected: (destination) {
          final location = switch (destination) {
            MujahidDestination.home => AppRoutes.home,
            MujahidDestination.settings => AppRoutes.settings,
            MujahidDestination.prayer => AppRoutes.prayer,
            MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
            MujahidDestination.ai => AppRoutes.aiAssistant,
            MujahidDestination.quran => AppRoutes.quran,
          };
          appNavigate(context, location);
        },
      ),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTopBar(title: 'الأحاديث', onBack: _handleBack),
            const SizedBox(height: 6),
            Row(
              children: [
                const AppIconTile(icon: Icons.menu_book_rounded, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مكتبة السنة النبوية',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.heading,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FutureBuilder<int>(
                        future: _countFuture,
                        builder: (context, snapshot) => Text(
                          snapshot.hasData
                              ? '${arabicDigits(snapshot.data!)} حديثًا • '
                                    'ابحث واقرأ وتدبّر'
                              : 'ابحث في الأحاديث واقرأ وتدبّر',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _SearchField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              hint: 'ابحث بكلمة من نص الحديث…',
              onClear: _searchController.text.isEmpty
                  ? null
                  : () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  _query.isEmpty ? 'أحاديث المجموعة' : 'نتائج البحث',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.heading,
                  ),
                ),
                const Spacer(),
                if (_hadiths.isNotEmpty)
                  Text(
                    '${arabicDigits(_hadiths.length)}${_hasMore ? '+' : ''}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.muted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            FutureBuilder<void>(
              future: _loadFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return _MessageState(
                    icon: Icons.cloud_off_rounded,
                    title: 'تعذّر تحميل الأحاديث',
                    subtitle: 'تحقّق من المحاولة مرة أخرى.',
                    actionLabel: 'إعادة المحاولة',
                    onAction: _retry,
                  );
                }
                final hadiths = _hadiths;
                if (hadiths.isEmpty) {
                  return _MessageState(
                    icon: Icons.search_off_rounded,
                    title: 'لا توجد أحاديث مطابقة',
                    subtitle: _query.trim().isEmpty
                        ? null
                        : 'جرّب كلمة أخرى أو امسح البحث.',
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final hadith in hadiths) ...[
                      _HadithTile(
                        hadith: hadith,
                        onTap: () => context.pushNamed(
                          'hadith-detail',
                          pathParameters: {'hadithId': hadith.id},
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 2),
                    if (_hasMore)
                      SizedBox(
                        width: double.infinity,
                        child: AppOutlineButton(
                          label: _loadingMore
                              ? 'جارٍ تحميل المزيد…'
                              : 'تحميل المزيد من الأحاديث',
                          iconWidget: _loadingMore
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : null,
                          icon: _loadingMore ? null : Icons.expand_more_rounded,
                          onPressed: _loadingMore ? null : _loadMore,
                          height: 50,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Search field component.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.hint,
    this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search_rounded, color: colors.accent),
          suffixIcon: onClear == null
              ? null
              : IconButton(
                  tooltip: 'مسح البحث',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
        textDirection: TextDirection.rtl,
      ),
    );
  }
}

/// Hadith tile component for the collection list.
class _HadithTile extends StatelessWidget {
  const _HadithTile({required this.hadith, required this.onTap});

  final Hadith hadith;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border.withValues(alpha: .7)),
            ),
            child: Text(
              arabicDigits(hadith.number),
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HafsText(
                  normalizeUthmaniSukun(hadith.text),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFamily: 'QuranUthmani',
                    color: colors.heading,
                    height: 1.9,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hadith.source,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _HadithActionButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'نسخ الحديث',
                      onPressed: () => _copy(context),
                    ),
                    const SizedBox(width: 4),
                    _HadithActionButton(
                      icon: Icons.share_outlined,
                      tooltip: 'مشاركة الحديث',
                      onPressed: () => _share(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: '${hadith.text}\n\n${hadith.source}'),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: 'حديث نبوي',
          text: '${hadith.text}\n\n${hadith.source}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذرت المشاركة الآن')));
    }
  }
}

/// Small rounded icon button used for the copy/share actions on a hadith tile.
class _HadithActionButton extends StatelessWidget {
  const _HadithActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      color: colors.accent,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      style: IconButton.styleFrom(
        backgroundColor: colors.accentSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconTile(icon: icon, size: 56, radius: 18),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.heading,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              AppOutlineButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
