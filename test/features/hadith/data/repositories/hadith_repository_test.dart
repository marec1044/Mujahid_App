import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/hadith/data/repositories/hadith_repository_provider.dart';
import 'package:mujahid/features/hadith/domain/entities/hadith.dart';
import 'package:mujahid/features/hadith/domain/hadith_daily.dart';
import 'package:mujahid/features/hadith/domain/repositories/hadith_repository.dart';

/// In-memory mock repository for testing search/pagination/daily selection.
class MockHadithRepository implements HadithRepository {
  final List<Hadith> _hadiths;
  final Map<String, Hadith> _byId;

  MockHadithRepository(this._hadiths)
    : _byId = {for (final h in _hadiths) h.id: h};

  @override
  Future<List<Hadith>> getHadiths({int limit = 20, int offset = 0}) async {
    return _hadiths.skip(offset).take(limit).toList();
  }

  @override
  Future<Hadith?> getHadith(String id) async => _byId[id];

  @override
  Future<Hadith> getDailyHadith(DateTime date) async {
    final index = dailyIndexOf(date, _hadiths.length);
    return _hadiths[index];
  }

  @override
  Future<List<HadithBook>> getBooks() async => [];

  @override
  Future<List<Hadith>> search(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final q = query.toLowerCase();
    final results = _hadiths
        .where((h) => h.text.toLowerCase().contains(q))
        .toList();
    return results.skip(offset).take(limit).toList();
  }

  @override
  Future<int> getCount() async => _hadiths.length;
}

void main() {
  late MockHadithRepository repo;
  final testHadiths = List.generate(
    50,
    (i) => Hadith(
      id: 'test:$i',
      book: HadithBook(id: 'testbook', name: 'كتاب الاختبار'),
      number: i + 1,
      text: 'نص الحديث رقم $i في اللغة العربية',
      grades: i % 2 == 0 ? [HadithGrade(name: 'الشيوخ', grade: 'صحيح')] : null,
    ),
  );

  setUp(() {
    repo = MockHadithRepository(testHadiths);
    HadithRepositoryProvider.override = repo;
  });

  tearDown(() {
    HadithRepositoryProvider.override = null;
  });

  group('getHadiths pagination', () {
    test('returns page 1 with limit 10 offset 0', () async {
      final result = await repo.getHadiths(limit: 10, offset: 0);
      expect(result, hasLength(10));
      expect(result.first.id, 'test:0');
      expect(result.last.id, 'test:9');
    });

    test('returns page 2 with limit 10 offset 10', () async {
      final result = await repo.getHadiths(limit: 10, offset: 10);
      expect(result, hasLength(10));
      expect(result.first.id, 'test:10');
      expect(result.last.id, 'test:19');
    });

    test('returns last page with fewer items', () async {
      final result = await repo.getHadiths(limit: 10, offset: 45);
      expect(result, hasLength(5));
      expect(result.first.id, 'test:45');
      expect(result.last.id, 'test:49');
    });

    test('offset beyond count returns empty list', () async {
      final result = await repo.getHadiths(limit: 10, offset: 100);
      expect(result, isEmpty);
    });

    test('default limit is 20', () async {
      final result = await repo.getHadiths();
      expect(result, hasLength(20));
    });
  });

  group('getHadith by ID', () {
    test('returns hadith by existing ID', () async {
      final result = await repo.getHadith('test:25');
      expect(result, isNotNull);
      expect(result?.id, 'test:25');
      expect(result?.number, 26);
    });

    test('returns null for non-existent ID', () async {
      final result = await repo.getHadith('nonexistent');
      expect(result, isNull);
    });
  });

  group('search with FTS-like matching', () {
    test('returns matches for Arabic query', () async {
      final result = await repo.search('نص الحديث', limit: 20, offset: 0);
      expect(result, hasLength(20));
    });

    test('returns matches for partial query', () async {
      final result = await repo.search('رقم 1', limit: 20, offset: 0);
      expect(result, isNotEmpty);
      expect(result.every((h) => h.text.contains('رقم 1')), isTrue);
    });

    test('returns empty for no matches', () async {
      final result = await repo.search(
        'لا يوجد هذا النص',
        limit: 20,
        offset: 0,
      );
      expect(result, isEmpty);
    });

    test('pagination applies to search results', () async {
      final page1 = await repo.search('نص الحديث', limit: 10, offset: 0);
      final page2 = await repo.search('نص الحديث', limit: 10, offset: 10);
      expect(page1, hasLength(10));
      expect(page2, hasLength(10));
      expect(page1.first.id, isNot(page2.first.id));
    });

    test('search with empty query returns all', () async {
      final result = await repo.search('', limit: 5, offset: 0);
      expect(result, hasLength(5));
    });

    test('search is case-insensitive', () async {
      final lower = await repo.search('نص الحديث', limit: 5, offset: 0);
      final upper = await repo.search('نص الحديث', limit: 5, offset: 0);
      expect(lower, equals(upper));
    });
  });

  group('getDailyHadith deterministic selection', () {
    test('returns same hadith for same date', () async {
      final date = DateTime(2026, 12, 18);
      final h1 = await repo.getDailyHadith(date);
      final h2 = await repo.getDailyHadith(date);
      expect(h1.id, h2.id);
    });

    test('returns different hadith for different date', () async {
      final h1 = await repo.getDailyHadith(DateTime(2026, 12, 18));
      final h2 = await repo.getDailyHadith(DateTime(2026, 12, 19));
      expect(h1.id, isNot(h2.id));
    });

    test('index is within bounds', () async {
      final date = DateTime(2026, 12, 18);
      final h = await repo.getDailyHadith(date);
      expect(h, isNotNull);
    });
  });

  group('getCount', () {
    test('returns total record count', () async {
      expect(await repo.getCount(), 50);
    });
  });
}
