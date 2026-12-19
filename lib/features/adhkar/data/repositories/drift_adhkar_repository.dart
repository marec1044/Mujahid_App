import '../../../../core/database/app_database.dart' as db;
import '../../../../shared/utils/arabic_digits.dart';
import '../../domain/entities/adhkar_category.dart';
import '../../domain/entities/dhikr.dart';
import '../../domain/repositories/adhkar_repository.dart';

/// Drift implementation of [AdhkarRepository] over the shared local database.
///
/// Reads the `adhkar` table populated by `AdhkarLoader`. The class only reads:
/// it never writes nor triggers an import, and it holds no caches or streams.
class DriftAdhkarRepository implements AdhkarRepository {
  /// Creates a repository over [database].
  ///
  /// Production passes `AppDatabase.instance`; tests pass
  /// `AppDatabase.inMemory()` after running the loader.
  DriftAdhkarRepository({required db.AppDatabase database}) : _db = database;

  final db.AppDatabase _db;

  /// The display order of the bundled categories. Unknown categories, if any
  /// are ever added to the asset, are appended in first-seen order.
  static const _categoryOrder = <String>[
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار النوم',
    'أذكار الاستيقاظ',
    'أذكار اللبس والوضوء والخلاء',
    'أذكار الصلاة والوضوء',
    'أذكار بعد الصلاة',
    'أدعية الهم والكرب والوسوسة',
    'أدعية الموت والمرض',
    'أدعية المطر والريح والاستحضار',
    'أذكار الطعام',
    'أدعية المجلس والزواج والفضائل',
    'أذكار السفر',
    'فضل الذكر والأذكار الجامعة',
  ];

  @override
  Future<List<AdhkarCategory>> getCategories() async {
    final rows = await _db.select(_db.adhkar).get();
    if (rows.isEmpty) return const [];

    final grouped = <String, List<db.AdhkarData>>{};
    for (final row in rows) {
      grouped.putIfAbsent(row.category, () => []).add(row);
    }

    final names = grouped.keys.toList()
      ..sort((a, b) => _orderOf(a).compareTo(_orderOf(b)));

    return [for (final name in names) _toCategory(name, grouped[name]!)];
  }

  @override
  Future<AdhkarCategory?> getCategory(String id) async {
    final categories = await getCategories();
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  static int _orderOf(String name) {
    final index = _categoryOrder.indexOf(name);
    return index < 0 ? _categoryOrder.length : index;
  }

  AdhkarCategory _toCategory(String name, List<db.AdhkarData> rows) {
    final sorted = [...rows]
      ..sort((a, b) => _idNumber(a.id).compareTo(_idNumber(b.id)));
    final dhikrs = [
      for (var i = 0; i < sorted.length; i++) _toDhikr(sorted[i], i),
    ];
    final stripped = name.replaceFirst(RegExp(r'^أذكار\s+'), '');

    return AdhkarCategory(
      id: _slug(name),
      title: name,
      subtitle: 'وردٌ من الأذكار المأثورة',
      detail: '${arabicDigits(dhikrs.length)} أذكار',
      sessionTitle: 'ورد $stripped',
      wirdLabel: 'ورد $stripped',
      completionNote: 'حُفظ اكتمال وردك.',
      dhikrs: dhikrs,
    );
  }

  Dhikr _toDhikr(db.AdhkarData row, int index) {
    return Dhikr(
      id: row.id,
      title: _titleFrom(row.content, index),
      text: row.content,
      source: row.source,
      virtue: row.virtue,
      targetCount: row.repeatCount,
      estimatedMinutes: _estimatedMinutes(row.repeatCount),
    );
  }

  /// The table has no title column, so use the first short clause of the text
  /// as a label, falling back to the dhikr position when the text has none.
  static String _titleFrom(String text, int index) {
    final firstClause = text
        .trim()
        .split(RegExp(r'[\n،,.:؛]'))
        .first
        .replaceAll(RegExp(r'[.،,؛:]+$'), '')
        .trim();
    if (firstClause.isEmpty) return 'الذكر ${arabicDigits(index + 1)}';
    return firstClause.length <= 48
        ? firstClause
        : '${firstClause.substring(0, 48).trim()}…';
  }

  static int _estimatedMinutes(int repeats) {
    final minutes = (repeats / 10).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  static int _idNumber(String id) {
    final match = RegExp(r'(\d+)$').firstMatch(id);
    return match == null ? 0 : int.tryParse(match.group(1)!) ?? 0;
  }

  static String _slug(String name) => switch (name) {
    'أذكار الصباح' => 'morning',
    'أذكار المساء' => 'evening',
    'أذكار النوم' => 'sleep',
    'أذكار الاستيقاظ' => 'wake',
    'أذكار اللبس والوضوء والخلاء' => 'cleanliness',
    'أذكار الصلاة والوضوء' => 'prayer',
    'أذكار بعد الصلاة' => 'after_prayer',
    'أذكار الطعام' => 'food',
    'أذكار السفر' => 'travel',
    'أدعية الهم والكرب والوسوسة' => 'hardship',
    'أدعية الموت والمرض' => 'death',
    'أدعية المطر والريح والاستحضار' => 'weather',
    'أدعية المجلس والزواج والفضائل' => 'social',
    'فضل الذكر والأذكار الجامعة' => 'virtues',
    _ => name,
  };
}
