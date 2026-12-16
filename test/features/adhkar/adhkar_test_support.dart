import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/database/adhkar_loader.dart';
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/features/adhkar/data/repositories/adhkar_repository_provider.dart';
import 'package:mujahid/features/adhkar/data/repositories/drift_adhkar_repository.dart';
import 'package:mujahid/features/adhkar/domain/entities/adhkar_category.dart';

/// Opens an in-memory database, loads the real bundled adhkar, and points the
/// UI at it for the duration of the test.
Future<List<AdhkarCategory>> loadAdhkarCategories() async {
  final database = AppDatabase.inMemory();
  addTearDown(database.close);
  await AdhkarLoader(database: database).loadIfNeeded();

  final repository = DriftAdhkarRepository(database: database);
  AdhkarRepositoryProvider.override = repository;
  addTearDown(() => AdhkarRepositoryProvider.override = null);

  return repository.getCategories();
}
