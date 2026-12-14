import '../entities/adhkar_category.dart';

/// Read-only access to the adhkar content stored in the shared Drift database.
///
/// The rows are imported from `assets/data/adhkar.json` by `AdhkarLoader`
/// during app bootstrap. Screens must depend on this interface instead of the
/// Drift tables or a hardcoded catalog.
abstract interface class AdhkarRepository {
  /// Returns every category with its remembrances, in display order.
  ///
  /// The category `id` is a stable slug (`morning`, `evening`, ...) so routes
  /// and the completion store can keep using it. Each dhikr keeps its real
  /// table id (`m-1`, `f-1`, ...).
  Future<List<AdhkarCategory>> getCategories();

  /// Returns the category whose slug matches [id], or `null` when unknown.
  Future<AdhkarCategory?> getCategory(String id);
}
