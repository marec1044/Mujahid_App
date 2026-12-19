import '../repositories/fajr_companions_repository.dart';

class CreateFajrCircle {
  const CreateFajrCircle(this._repository);

  final FajrCompanionsRepository _repository;

  Future<String> call({required String name, required String ownerUserId}) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Circle name cannot be empty.');
    }
    // Ownership is assigned by the authenticated backend user.
    return _repository.createCircle(name: normalizedName);
  }
}
