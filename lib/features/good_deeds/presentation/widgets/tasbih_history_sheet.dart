import 'package:flutter/material.dart';

import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/utils/arabic_date.dart';
import 'package:mujahid/shared/utils/arabic_digits.dart';

import '../state/tasbih_history_store.dart';

/// Opens the saved-counts log in a bottom sheet.
Future<void> showTasbihHistorySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const TasbihHistorySheet(),
  );
}

class TasbihHistorySheet extends StatefulWidget {
  const TasbihHistorySheet({super.key, this.store});

  final TasbihHistoryStore? store;

  @override
  State<TasbihHistorySheet> createState() => _TasbihHistorySheetState();
}

class _TasbihHistorySheetState extends State<TasbihHistorySheet> {
  late final TasbihHistoryStore _store = widget.store ?? TasbihHistoryStore();
  List<TasbihHistoryEntry>? _entries;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await _store.load();
    if (!mounted) return;
    setState(() => _entries = entries);
  }

  Future<void> _clear() async {
    final palette = WorshipPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border),
        ),
        title: Text(
          'مسح السجل؟',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: palette.heading,
          ),
        ),
        content: Text(
          'سيتم حذف كل التسبيحات المحفوظة من هذا الجهاز.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            height: 1.8,
            color: palette.muted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'إلغاء',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w600,
                color: palette.muted,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: palette.button,
              foregroundColor: palette.onButton,
              textStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _store.clear();
    if (!mounted) return;
    setState(() => _entries = const []);
  }

  String _entriesLabel(int count) {
    if (count == 1) return 'تسجيل واحد محفوظ';
    if (count == 2) return 'تسجيلان محفوظان';
    if (count <= 10) return '${arabicDigits(count)} تسجيلات محفوظة';
    return '${arabicDigits(count)} تسجيلًا محفوظًا';
  }

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final entries = _entries;

    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.72,
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: palette.border)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: palette.strongBorder.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.iconBackground,
                      border: Border.all(
                        color: palette.goldSoft.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      size: 20,
                      color: palette.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سجل التسبيحات',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entries == null
                              ? 'جارٍ التحميل...'
                              : entries.isEmpty
                              ? 'لا توجد تسجيلات بعد'
                              : _entriesLabel(entries.length),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 21,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),
            Expanded(
              child: entries == null
                  ? Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: palette.gold,
                        ),
                      ),
                    )
                  : entries.isEmpty
                  ? const _EmptyHistory()
                  : _HistoryList(entries: entries),
            ),
            if (entries != null && entries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: _clear,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: palette.muted,
                    ),
                    label: Text(
                      'مسح السجل',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.entries});

  final List<TasbihHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    String? lastLabel;

    for (final entry in entries) {
      final label = arabicDateLabel(entry.savedAt);
      if (label != lastLabel) {
        children.add(_DateHeader(label: label));
        lastLabel = label;
      }
      children.add(_HistoryTile(entry: entry));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      children: children,
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Transform.rotate(
            angle: 0.785,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.gold,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.gold,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: palette.border)),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});

  final TasbihHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.dhikr,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    height: 1.7,
                    fontWeight: FontWeight.w700,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: palette.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      arabicTimeLabel(entry.savedAt),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: palette.iconBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: palette.goldSoft.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                Text(
                  arabicDigits(entry.count),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 19,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: palette.gold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.isUnlimited
                      ? 'بلا حدود'
                      : 'من ${arabicDigits(entry.target)}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 9.5,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.iconBackground,
                border: Border.all(
                  color: palette.goldSoft.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(
                Icons.bookmarks_outlined,
                size: 30,
                color: palette.gold,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'لا توجد تسبيحات محفوظة بعد',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'اضغط «حفظ» بعد التسبيح ليظهر العدد هنا مع تاريخه.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                height: 1.7,
                color: palette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
