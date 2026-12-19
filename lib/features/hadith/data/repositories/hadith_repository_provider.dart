import 'package:flutter/services.dart';

import '../../domain/repositories/hadith_repository.dart';
import 'asset_hadith_repository.dart';

/// Provides the app-wide [HadithRepository].
///
/// Production loads the bundled [hadith.sqlite] asset asynchronously and
/// creates [AssetHadithRepository]. Widget tests can swap in a repository over
/// an in-memory database through [override].
abstract final class HadithRepositoryProvider {
  static HadithRepository? _override;
  static Future<HadithRepository>? _production;

  /// Production repository that reads the bundled asset.
  ///
  /// The asset load is asynchronous, so this returns a [Future].
  static Future<HadithRepository> get instance async {
    final override = _override;
    if (override != null) return override;
    return _production ??= _loadProduction();
  }

  static Future<HadithRepository> _loadProduction() async {
    final bundle = await rootBundle.load('assets/data/hadith.sqlite');
    return AssetHadithRepository(
      bundle: ByteData.view(
        bundle.buffer,
        bundle.offsetInBytes,
        bundle.lengthInBytes,
      ),
    );
  }

  /// Replaces the repository, or restores the production one with `null`.
  static set override(HadithRepository? repository) {
    _override = repository;
    if (repository != null) _production = null;
  }
}
