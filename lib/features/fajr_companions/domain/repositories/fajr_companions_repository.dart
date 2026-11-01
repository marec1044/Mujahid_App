import '../entities/fajr_check_in.dart';
import '../entities/fajr_circle.dart';
import '../entities/fajr_circle_invite.dart';

abstract interface class FajrCompanionsRepository {
  Future<FajrCircle> createCircle({
    required String name,
    required String ownerUserId,
  });

  Future<void> joinWithInvite({
    required String inviteCode,
    required String userId,
  });

  Future<FajrCircleInvite> createInvite({
    required String circleId,
    required String createdByUserId,
    required DateTime expiresAt,
  });

  Future<void> recordCheckIn(FajrCheckIn checkIn);

  Stream<List<FajrCircle>> watchMyCircles(String userId);

  Stream<List<FajrCheckIn>> watchVisibleCheckIns({
    required String circleId,
    required String dayKey,
    required String requestingUserId,
  });
}
