import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/hadith/data/repositories/hadith_repository_provider.dart';
import 'package:mujahid/features/hadith/domain/entities/hadith.dart';
import 'package:mujahid/features/hadith/domain/repositories/hadith_repository.dart';
import 'package:mujahid/features/hadith/presentation/pages/hadith_collection_page.dart';

class _FakeHadithRepository implements HadithRepository {
  _FakeHadithRepository(this.items);

  final List<Hadith> items;

  @override
  Future<List<Hadith>> getHadiths({int limit = 20, int offset = 0}) async =>
      items.skip(offset).take(limit).toList();

  @override
  Future<Hadith?> getHadith(String id) async =>
      items.where((h) => h.id == id).firstOrNull;

  @override
  Future<Hadith> getDailyHadith(DateTime date) async => items.first;

  @override
  Future<List<HadithBook>> getBooks() async => const [
    HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
  ];

  @override
  Future<int> getCount() async => items.length;

  @override
  Future<List<Hadith>> search(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final matches = query.trim().isEmpty
        ? items
        : items.where((h) => h.text.contains(query.trim())).toList();
    return matches.skip(offset).take(limit).toList();
  }
}

void main() {
  testWidgets('hadith text uses the Hafs font with fallback', (tester) async {
    final items = [
      const Hadith(
        id: 'bukhari:1',
        book: HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
        number: 1,
        text: 'نص تجريبي.',
      ),
    ];
    HadithRepositoryProvider.override = _FakeHadithRepository(items);
    addTearDown(() => HadithRepositoryProvider.override = null);

    await tester.pumpWidget(const MaterialApp(home: HadithCollectionPage()));
    await tester.pumpAndSettle();

    final textFinder = find.text('نص تجريبي.');
    expect(textFinder, findsOneWidget);

    final textWidget = tester.widget<Text>(textFinder);
    expect(textWidget.style?.fontFamily, 'KFGQPCUthmanicHafs');
    expect(textWidget.style?.fontFamilyFallback, contains('IBMPlexSansArabic'));
  });
}
