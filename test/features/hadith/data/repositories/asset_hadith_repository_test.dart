import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/hadith/data/repositories/asset_hadith_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AssetHadithRepository repo;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('hadith_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    final data = await rootBundle.load('assets/data/hadith.sqlite');
    repo = AssetHadithRepository(bundle: data);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('reads the bundled database and paginates', () async {
    expect(await repo.getCount(), 450);

    final page = await repo.getHadiths(limit: 5, offset: 0);
    expect(page, hasLength(5));
    expect(page.first.text, isNotEmpty);
    expect(page.first.book.name, isNotEmpty);

    final single = await repo.getHadith(page.first.id);
    expect(single?.id, page.first.id);
    expect(await repo.getHadith('missing:1'), isNull);

    final offsetPage = await repo.getHadiths(limit: 5, offset: 5);
    expect(offsetPage, hasLength(5));
    expect(offsetPage.first.id, isNot(page.first.id));

    final books = await repo.getBooks();
    expect(books, hasLength(2));
    expect(books.map((b) => b.id), containsAll(['bukhari', 'muslim']));
  });

  test('bundle contains only 450 authentic Bukhari/Muslim hadiths', () async {
    final all = await repo.getHadiths(limit: 500);
    expect(all, hasLength(450));
    expect(all.every((h) => ['bukhari', 'muslim'].contains(h.book.id)), isTrue);
    expect(all.every((h) => h.text.trim().isNotEmpty), isTrue);
    expect(
      all.every(
        (h) =>
            h.grades != null &&
            h.grades!.isNotEmpty &&
            h.grades!.every((g) => g.grade == 'صحيح'),
      ),
      isTrue,
    );
  });

  test('search handles definite articles and book names', () async {
    final withAl = await repo.search('العلم', limit: 20);
    expect(withAl, isNotEmpty);

    final intention = await repo.search('النية', limit: 20);
    expect(intention, isNotEmpty);

    final bukhari = await repo.search('البخاري', limit: 500);
    expect(bukhari, hasLength(225));
    expect(bukhari.every((h) => h.book.id == 'bukhari'), isTrue);
  });

  test(
    'searches normalized Arabic text and selects a stable daily hadith',
    () async {
      final results = await repo.search('اللَّه', limit: 10);
      expect(results, isNotEmpty);
      expect(results.length, lessThanOrEqualTo(10));

      final daily1 = await repo.getDailyHadith(DateTime(2026, 12, 19));
      final daily2 = await repo.getDailyHadith(DateTime(2026, 12, 19));
      expect(daily1.id, daily2.id);
      expect(daily1.text, isNotEmpty);
    },
  );
}
