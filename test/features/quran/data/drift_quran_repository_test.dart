import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/core/database/quran_loader.dart';
import 'package:mujahid/features/quran/data/repositories/drift_quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late DriftQuranRepository repository;

  setUp(() async {
    database = AppDatabase.inMemory();
    addTearDown(database.close);
    await QuranLoader(database: database).loadIfNeeded();
    repository = DriftQuranRepository(database: database);
  });

  group('DriftQuranRepository', () {
    test('exposes all 114 bundled surahs', () async {
      final surahs = await repository.getSurahs();

      expect(surahs, hasLength(114));
      expect(surahs.first.number, 1);
      expect(surahs.first.name, 'الفاتحة');
      expect(surahs.first.type, 'meccan');
    });

    test('resolves a single surah by number', () async {
      final surah = await repository.getSurah(1);

      expect(surah, isNotNull);
      expect(surah!.name, 'الفاتحة');
      expect(surah.type, 'meccan');

      expect(await repository.getSurah(999), isNull);
    });

    test('returns the first ayahs of Al-Fatihah ordered by number', () async {
      final ayahs = await repository.getAyahs(1, limit: 5);

      expect(ayahs, hasLength(5));
      expect(ayahs.map((ayah) => ayah.number).toList(), [1, 2, 3, 4, 5]);
      expect(ayahs.first.text, 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ');
      expect(ayahs.first.sajda, isFalse);
      expect(ayahs.first.page, isNull);
      expect(ayahs.first.juz, isNull);
    });

    test('respects the optional ayah limit', () async {
      final limited = await repository.getAyahs(1, limit: 2);
      final unlimited = await repository.getAyahs(1);

      expect(limited, hasLength(2));
      expect(unlimited, hasLength(7));
    });

    test('reads the final surah of the dataset', () async {
      final ayahs = await repository.getAyahs(114);

      expect(ayahs, hasLength(6));
      expect(ayahs.every((ayah) => ayah.text.trim().isNotEmpty), isTrue);
    });

    test('returns an empty list for an unknown surah', () async {
      expect(await repository.getAyahs(999), isEmpty);
    });
  });
}
