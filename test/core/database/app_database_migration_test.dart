import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/adhkar_loader.dart';
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/core/database/quran_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'v2 to v3 migration adds the Quran tables without losing Adhkar',
    () async {
      final database = AppDatabase.inMemory();
      addTearDown(database.close);

      await AdhkarLoader(database: database).loadIfNeeded();

      // Simulate an installed v2 database, which has no Quran tables.
      await database.customStatement('DROP TABLE IF EXISTS quran_ayahs');
      await database.customStatement('DROP TABLE IF EXISTS quran_surahs');

      await database.migration.onUpgrade(Migrator(database), 2, 3);

      expect(await database.select(database.adhkar).get(), hasLength(302));
      expect(await database.select(database.quranSurahs).get(), isEmpty);
      expect(await database.select(database.quranAyahs).get(), isEmpty);

      expect(await QuranLoader(database: database).loadIfNeeded(), isTrue);
      expect(await database.select(database.quranSurahs).get(), hasLength(114));
      expect(await database.select(database.quranAyahs).get(), hasLength(6236));
      expect(await database.select(database.adhkar).get(), hasLength(302));
    },
  );
}
