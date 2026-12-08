import '../entities/fajr_circle.dart';
import '../repositories/fajr_companions_repository.dart';

class CreateFajrCircle {
  const CreateFajrCircle(this._repository);

  final FajrCompanionsRepository _repository;

  Future<FajrCircle> call({required String name, required String ownerUserId}) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Circle name cannot be empty.');
    }
    return _repository.createCircle(
      name: normalizedName,
      ownerUserId: ownerUserId,
    );
  }
}
