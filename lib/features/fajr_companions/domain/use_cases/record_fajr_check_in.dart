import '../entities/fajr_check_in.dart';
import '../repositories/fajr_companions_repository.dart';

class RecordFajrCheckIn {
  const RecordFajrCheckIn(this._repository);

  final FajrCompanionsRepository _repository;

  Future<void> call(FajrCheckIn checkIn) => _repository.recordCheckIn(checkIn);
}
