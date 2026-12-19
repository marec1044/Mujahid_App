import '../repositories/fajr_companions_repository.dart';

class CreateFajrCircleInvite {
  const CreateFajrCircleInvite(this._repository);

  final FajrCompanionsRepository _repository;

  Future<String> call({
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
    // Invite metadata and expiry are owned by the backend invite-code flow.
    return _repository.createInviteCode(circleId);
  }
}
