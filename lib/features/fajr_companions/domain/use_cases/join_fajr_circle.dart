import '../repositories/fajr_companions_repository.dart';

class JoinFajrCircle {
  const JoinFajrCircle(this._repository);

  final FajrCompanionsRepository _repository;

  Future<void> call({required String inviteCode, required String userId}) {
    final normalizedCode = inviteCode.trim();
    if (normalizedCode.isEmpty) {
      throw ArgumentError.value(
        inviteCode,
        'inviteCode',
        'Invite code cannot be empty.',
      );
    }
    return _repository.joinWithInvite(
      inviteCode: normalizedCode,
      userId: userId,
    );
  }
}
