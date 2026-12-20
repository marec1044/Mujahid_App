import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  testWidgets('search filters the collection and shows the empty state', (
    tester,
  ) async {
    final items = [
      for (var i = 1; i <= 25; i++)
        Hadith(
          id: 'bukhari:$i',
          book: const HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
          number: i,
          text: i == 21 ? 'إنما الأعمال بالنيات' : 'حديث تجريبي رقم $i',
          grades: const [HadithGrade(name: 'البخاري', grade: 'صحيح')],
        ),
    ];
    HadithRepositoryProvider.override = _FakeHadithRepository(items);
    addTearDown(() => HadithRepositoryProvider.override = null);

    await tester.pumpWidget(const MaterialApp(home: HadithCollectionPage()));
    await tester.pumpAndSettle();

    expect(find.text('حديث تجريبي رقم 1'), findsOneWidget);
    expect(find.text('إنما الأعمال بالنيات'), findsNothing);

    await tester.enterText(find.byType(TextField), 'النيات');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('إنما الأعمال بالنيات'), findsOneWidget);
    expect(find.text('حديث تجريبي رقم 1'), findsNothing);
    expect(find.text('نتائج البحث'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'كلمة غير موجودة');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد أحاديث مطابقة'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('حديث تجريبي رقم 1'), findsOneWidget);
  });

  testWidgets('each hadith can be copied without opening it', (tester) async {
    final items = [
      const Hadith(
        id: 'bukhari:1',
        book: HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
        number: 1,
        text: 'إنما الأعمال بالنيات',
        grades: [HadithGrade(name: 'البخاري', grade: 'صحيح')],
      ),
    ];
    HadithRepositoryProvider.override = _FakeHadithRepository(items);
    addTearDown(() => HadithRepositoryProvider.override = null);

    final copied = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(const MaterialApp(home: HadithCollectionPage()));
    await tester.pumpAndSettle();

    expect(find.byTooltip('نسخ الحديث'), findsOneWidget);
    expect(find.byTooltip('مشاركة الحديث'), findsOneWidget);

    await tester.tap(find.byTooltip('نسخ الحديث'));
    await tester.pumpAndSettle();

    expect(copied, hasLength(1));
    expect(copied.single, contains('إنما الأعمال بالنيات'));
    expect(find.text('تم النسخ'), findsOneWidget);
  });

  testWidgets('each hadith can be shared without opening it', (tester) async {
    final items = [
      const Hadith(
        id: 'bukhari:1',
        book: HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
        number: 1,
        text: 'إنما الأعمال بالنيات',
        grades: [HadithGrade(name: 'البخاري', grade: 'صحيح')],
      ),
    ];
    HadithRepositoryProvider.override = _FakeHadithRepository(items);
    addTearDown(() => HadithRepositoryProvider.override = null);

    final shared = <Map<Object?, Object?>>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      if (call.method == 'share') {
        shared.add(call.arguments as Map<Object?, Object?>);
      }
      return 'dev.fluttercommunity.plus/share/success';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(shareChannel, null));

    await tester.pumpWidget(const MaterialApp(home: HadithCollectionPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('مشاركة الحديث'));
    await tester.pumpAndSettle();

    expect(shared, hasLength(1));
    expect(shared.single['text'], contains('إنما الأعمال بالنيات'));
    expect(shared.single['title'], 'حديث نبوي');
  });
}
