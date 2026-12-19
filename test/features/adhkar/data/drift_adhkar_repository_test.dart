import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/adhkar_loader.dart';
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/features/adhkar/data/repositories/drift_adhkar_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late DriftAdhkarRepository repository;

  setUp(() async {
    database = AppDatabase.inMemory();
    addTearDown(database.close);
    await AdhkarLoader(database: database).loadIfNeeded();
    repository = DriftAdhkarRepository(database: database);
  });

  group('DriftAdhkarRepository', () {
    test('exposes the bundled rows grouped into fourteen categories', () async {
      final categories = await repository.getCategories();

      expect(categories, hasLength(14));
      expect(
        categories.fold<int>(0, (total, c) => total + c.dhikrs.length),
        302,
      );
      expect(categories.map((c) => c.id), [
        'morning',
        'evening',
        'sleep',
        'wake',
        'cleanliness',
        'prayer',
        'after_prayer',
        'hardship',
        'death',
        'weather',
        'food',
        'social',
        'travel',
        'virtues',
      ]);
      expect(categories.first.title, 'أذكار الصباح');
      expect(categories.first.dhikrs, hasLength(41));
    });

    test('maps table fields to the UI entities', () async {
      final morning = await repository.getCategory('morning');

      expect(morning, isNotNull);
      final first = morning!.dhikrs.first;
      expect(first.id, 'm-1');
      expect(first.text, contains('أَصْبَحْنَا'));
      expect(first.source, isNotEmpty);
      expect(first.targetCount, 1);
      expect(first.title, isNotEmpty);
      expect(first.estimatedMinutes, greaterThan(0));

      final withVirtue = morning.dhikrs.firstWhere((d) => d.id == 'm-3');
      expect(withVirtue.virtue, isNotNull);
      expect(withVirtue.virtue, isNotEmpty);
    });

    test('returns null for an unknown category', () async {
      expect(await repository.getCategory('missing'), isNull);
      expect(await repository.getCategory('m-1'), isNull);
    });
  });
}
