import '../../../../core/database/app_database.dart';
import '../../domain/repositories/adhkar_repository.dart';
import 'drift_adhkar_repository.dart';

/// Provides the app-wide [AdhkarRepository].
///
/// Production reads the shared [AppDatabase.instance], which `AdhkarLoader`
/// fills during bootstrap. Widget tests swap in a repository over an in-memory
/// database through [override].
abstract final class AdhkarRepositoryProvider {
  static AdhkarRepository? _override;

  static AdhkarRepository get instance =>
      _override ?? DriftAdhkarRepository(database: AppDatabase.instance);

  /// Replaces the repository, or restores the production one with `null`.
  static set override(AdhkarRepository? repository) => _override = repository;
}
