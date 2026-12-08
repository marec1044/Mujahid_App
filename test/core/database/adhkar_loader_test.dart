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

  test('first run loads the 49 bundled entries exactly once', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(49));
    expect(rows.map((row) => row.id).toSet(), hasLength(49));
    expect(rows.map((row) => row.category).toSet(), {
      'أذكار الصباح',
      'أذكار المساء',
      'أذكار النوم',
      'أذكار الاستيقاظ',
      'أذكار بعد الصلاة',
      'أذكار الطعام',
      'أذكار السفر',
    });
    expect(rows.every((row) => row.source.trim().isNotEmpty), isTrue);
    expect(rows.where((row) => row.virtue != null), hasLength(26));
    expect(rows.where((row) => row.category == 'أذكار الصباح'), hasLength(15));
    expect(rows.where((row) => row.category == 'أذكار المساء'), hasLength(13));
    expect(rows.where((row) => row.category == 'أذكار النوم'), hasLength(10));
    expect(
      rows.where((row) => row.category == 'أذكار بعد الصلاة'),
      hasLength(6),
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
    expect(rows, hasLength(49));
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
    expect(await database.select(database.adhkar).get(), hasLength(50));

    expect(await loader.loadIfNeeded(), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(49));
    expect(rows.any((row) => row.id == 'stale'), isFalse);

    final version =
        await (database.select(database.localMetadata)
              ..where((table) => table.key.equals(kAdhkarContentVersionKey)))
            .getSingle();
    expect(version.value, kAdhkarContentVersion.toString());
  });
}
