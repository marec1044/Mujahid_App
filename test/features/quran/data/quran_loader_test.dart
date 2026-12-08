import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/core/database/quran_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppDatabase> openDatabase() async {
    final database = AppDatabase.inMemory();
    addTearDown(database.close);
    return database;
  }

  test('first run loads the full bundled offline dataset', () async {
    final database = await openDatabase();
    final loader = QuranLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);

    final surahs = await database.select(database.quranSurahs).get();
    expect(surahs, hasLength(114));

    final ayahs = await database.select(database.quranAyahs).get();
    expect(ayahs, hasLength(6236));

    final versionRow = await (database.select(
      database.localMetadata,
    )..where((table) => table.key.equals(kQuranContentVersionKey))).getSingle();
    expect(versionRow.value, kQuranContentVersion.toString());
  });

  test('a stored matching version skips the reload', () async {
    final database = await openDatabase();
    final loader = QuranLoader(database: database);

    expect(await loader.loadIfNeeded(), isTrue);
    expect(await loader.loadIfNeeded(), isFalse);

    final ayahs = await database.select(database.quranAyahs).get();
    expect(ayahs, hasLength(6236));
  });

  test('a changed content version replaces the previous rows', () async {
    final database = await openDatabase();
    final loader = QuranLoader(database: database);

    expect(await loader.loadIfNeeded(contentVersion: 1), isTrue);
    expect(await database.select(database.quranAyahs).get(), hasLength(6236));

    expect(await loader.loadIfNeeded(contentVersion: 2), isTrue);

    expect(await database.select(database.quranAyahs).get(), hasLength(6236));

    final versionRow = await (database.select(
      database.localMetadata,
    )..where((table) => table.key.equals(kQuranContentVersionKey))).getSingle();
    expect(versionRow.value, '2');
  });

  test('rejects datasets that do not match the expected shape', () async {
    final database = await openDatabase();
    final loader = QuranLoader(
      database: database,
      readJson: () async => jsonEncode(<Map<String, dynamic>>[
        {'number': 1, 'name': 'الفاتحة', 'type': 'meccan', 'verses': []},
      ]),
    );

    expectLater(loader.loadIfNeeded(), throwsFormatException);
  });
}
