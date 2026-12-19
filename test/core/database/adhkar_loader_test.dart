import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/adhkar_loader.dart';
import 'package:mujahid/core/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppDatabase> openDatabase() async {
    final database = AppDatabase.inMemory();
    addTearDown(database.close);
    return database;
  }

  test('first run loads the 299 bundled entries exactly once', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(299));
    expect(rows.map((row) => row.id).toSet(), hasLength(299));
    expect(rows.map((row) => row.category).toSet(), {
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
    });
    expect(rows.every((row) => row.source.trim().isNotEmpty), isTrue);
    expect(rows.where((row) => row.category == 'أذكار الصباح'), hasLength(22));
    expect(rows.where((row) => row.category == 'أذكار المساء'), hasLength(24));
    expect(rows.where((row) => row.category == 'أذكار النوم'), hasLength(29));
    expect(
      rows.where((row) => row.category == 'أذكار بعد الصلاة'),
      hasLength(5),
    );
    expect(rows.where((row) => row.category == 'أذكار الطعام'), hasLength(14));
    expect(rows.where((row) => row.category == 'أذكار السفر'), hasLength(14));
    expect(
      rows.where((row) => row.category == 'أذكار اللبس والوضوء والخلاء'),
      hasLength(12),
    );
    expect(
      rows.where((row) => row.category == 'أذكار الصلاة والوضوء'),
      hasLength(53),
    );
    expect(
      rows.where((row) => row.category == 'أدعية الهم والكرب والوسوسة'),
      hasLength(25),
    );
    expect(
      rows.where((row) => row.category == 'أدعية الموت والمرض'),
      hasLength(21),
    );
    expect(
      rows.where((row) => row.category == 'أدعية المطر والريح والاستحضار'),
      hasLength(10),
    );
    expect(
      rows.where((row) => row.category == 'أدعية المجلس والزواج والفضائل'),
      hasLength(18),
    );
    expect(
      rows.where((row) => row.category == 'فضل الذكر والأذكار الجامعة'),
      hasLength(47),
    );

    final morning = rows.singleWhere((row) => row.id == 'm-1');
    expect(morning.category, 'أذكار الصباح');
    expect(morning.repeatCount, 1);
    expect(morning.source, 'رواه مسلم (2723)');
    expect(morning.virtue, isNull);

    final sayyidAlIstighfar = rows.singleWhere((row) => row.id == 'm-3');
    expect(sayyidAlIstighfar.repeatCount, 1);
    expect(sayyidAlIstighfar.virtue, isNotNull);
  });

  test('same content version does not duplicate rows', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);
    expect(await loader.loadIfNeeded(), isFalse);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(299));
  });

  test('changed content version replaces existing rows', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(
      await loader.loadIfNeeded(contentVersion: kAdhkarContentVersion - 1),
      isTrue,
    );
    await database
        .into(database.adhkar)
        .insert(
          AdhkarCompanion.insert(
            id: 'stale',
            category: 'قديم',
            content: 'صف قديم',
            repeatCount: 1,
            source: 'مصدر',
          ),
        );
    expect(await database.select(database.adhkar).get(), hasLength(300));

    expect(await loader.loadIfNeeded(), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(299));
    expect(rows.any((row) => row.id == 'stale'), isFalse);

    final version =
        await (database.select(database.localMetadata)
              ..where((table) => table.key.equals(kAdhkarContentVersionKey)))
            .getSingle();
    expect(version.value, kAdhkarContentVersion.toString());
  });
}
