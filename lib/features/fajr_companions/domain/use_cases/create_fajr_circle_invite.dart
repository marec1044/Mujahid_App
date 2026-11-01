import '../entities/fajr_circle_invite.dart';
import '../repositories/fajr_companions_repository.dart';

class CreateFajrCircleInvite {
  const CreateFajrCircleInvite(this._repository);

  final FajrCompanionsRepository _repository;

  Future<FajrCircleInvite> call({
    required String circleId,
    required String createdByUserId,
    required DateTime expiresAt,
    DateTime? now,
  }) {
    if (!expiresAt.isAfter(now ?? DateTime.now())) {
      throw ArgumentError.value(
        expiresAt,
        'expiresAt',
        'Invite must expire in the future.',
      );
    }
    return _repository.createInvite(
      circleId: circleId,
      createdByUserId: createdByUserId,
      expiresAt: expiresAt,
    );
  }
}
