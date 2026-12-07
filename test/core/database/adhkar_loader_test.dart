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

  test('first run loads the seven bundled entries exactly once', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(7));
    expect(rows.map((row) => row.id).toSet(), {
      'morning_001',
      'morning_002',
      'evening_001',
      'after_prayer_001',
      'after_prayer_002',
      'sleep_001',
      'istighfar_001',
    });

    final morning = rows.singleWhere((row) => row.id == 'morning_001');
    expect(morning.category, 'الصباح');
    expect(
      morning.content,
      'أَصْبَحْنَا وَأَصْبَحَ المُلْكُ لِلَّهِ، وَالحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ...',
    );
    expect(morning.repeatCount, 1);
    expect(morning.source, 'رواه مسلم');
    expect(morning.virtue, isNull);

    final tasbih = rows.singleWhere((row) => row.id == 'after_prayer_002');
    expect(tasbih.repeatCount, 33);
    expect(tasbih.virtue, isNotNull);
  });

  test('same content version does not duplicate rows', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);
    expect(await loader.loadIfNeeded(), isFalse);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(7));
  });

  test('changed content version replaces existing rows', () async {
    final database = await openDatabase();
    final loader = AdhkarLoader(database: database);

    expect(await loader.loadIfNeeded(contentVersion: 1), isTrue);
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
    expect(await database.select(database.adhkar).get(), hasLength(8));

    expect(await loader.loadIfNeeded(contentVersion: 2), isTrue);

    final rows = await database.select(database.adhkar).get();
    expect(rows, hasLength(7));
    expect(rows.any((row) => row.id == 'stale'), isFalse);

    final version =
        await (database.select(database.localMetadata)
              ..where((table) => table.key.equals(kAdhkarContentVersionKey)))
            .getSingle();
    expect(version.value, '2');
  });
}
