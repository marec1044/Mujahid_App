import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../shared/utils/arabic_digits.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';
import '../../../../shared/widgets/hafs_text.dart';
import '../../data/repositories/hadith_repository_provider.dart';
import '../../domain/entities/hadith.dart';

String _arabicGradeName(String value) => switch (value) {
  'Al-Albani' => 'الألباني',
  'Muhammad Muhyi Al-Din Abdul Hamid' => 'محمد محيي الدين عبد الحميد',
  'Shuaib Al Arnaut' => 'شعيب الأرناؤوط',
  'Zubair Ali Zai' => 'زبير علي زئي',
  _ => value,
};

String _arabicGrade(String value) => switch (value) {
  'Sahih' => 'صحيح',
  'Hasan' => 'حسن',
  'Hasan Sahih' => 'حسن صحيح',
  'Daif' => 'ضعيف',
  'Sahih Lighairihi' => 'صحيح لغيره',
  'Sahih Li-Ghairihi' => 'صحيح لغيره',
  'Isnaad Hasan' => 'إسناده حسن',
  'Isnaad Sahih' => 'إسناده صحيح',
  _ => value,
};

/// Page that shows the details of a single Hadith.
class HadithDetailPage extends StatefulWidget {
  /// The hadith ID in "bookId:number" format (e.g. "bukhari:1").
  final String hadithId;

  const HadithDetailPage({required this.hadithId, super.key});

  @override
  State<HadithDetailPage> createState() => _HadithDetailPageState();
}

class _HadithDetailPageState extends State<HadithDetailPage> {
  late Future<Hadith> _hadithFuture;

  @override
  void initState() {
    super.initState();
    _hadithFuture = _loadHadith();
  }

  Future<Hadith> _loadHadith() async {
    final repo = await HadithRepositoryProvider.instance;
    final hadith = await repo.getHadith(widget.hadithId);
    if (hadith != null && mounted) {
      return hadith;
    }
    throw StateError('Hadith not found: ${widget.hadithId}');
  }

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.hadith);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      child: Column(
        children: [
          AppTopBar(title: 'تفاصيل الحديث', onBack: _handleBack),
          Expanded(
            child: FutureBuilder<Hadith>(
              future: _hadithFuture,
              builder: (context, snapshot) {
                // Loading
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                // Error
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'حدث خطأ: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  );
                }
                // Success
                final h = snapshot.data!;
                return _buildDetail(context, h);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetail(BuildContext context, Hadith h) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final bookName = h.book.name.isEmpty ? h.book.id : h.book.name;
    final grades = h.grades;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
            radius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIconTile(
                      icon: Icons.menu_book_rounded,
                      size: 42,
                      radius: 13,
                      iconSize: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bookName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.heading,
                        ),
                      ),
                    ),
                    Text(
                      'رقم ${arabicDigits(h.number)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Divider(color: colors.border, height: 1),
                const SizedBox(height: 18),
                HafsText(
                  normalizeUthmaniSukun(h.text),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: 'QuranUthmani',
                    fontSize: 17.5,
                    height: 1.9,
                    fontWeight: FontWeight.w400,
                    color: colors.heading,
                  ),
                ),
              ],
            ),
          ),
          if (grades != null && grades.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'التخريج والحكم',
              style: theme.textTheme.titleSmall?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.heading,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in grades)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.border.withValues(alpha: .7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${_arabicGradeName(g.name)}: '
                            '${_arabicGrade(g.grade)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.heading,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            '$bookName • الحديث رقم ${h.number}',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 12,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppPrimaryButton(
                  label: 'نسخ',
                  icon: Icons.copy_rounded,
                  height: 50,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: '${h.text}\n\n${h.source}'),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppOutlineButton(
                  label: 'مشاركة',
                  icon: Icons.share_outlined,
                  height: 50,
                  onPressed: () async {
                    final box = context.findRenderObject() as RenderBox?;
                    final origin = box != null && box.hasSize
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    try {
                      await SharePlus.instance.share(
                        ShareParams(
                          title: 'حديث نبوي',
                          text: '${h.text}\n\n${h.source}',
                          sharePositionOrigin: origin,
                        ),
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تعذرت المشاركة الآن')),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
