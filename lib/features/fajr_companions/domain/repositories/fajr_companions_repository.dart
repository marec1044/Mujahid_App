import '../entities/fajr_circle.dart';
import '../entities/fajr_friend_request.dart';
import '../entities/fajr_group_member.dart';
import '../entities/fajr_schedule.dart';
import '../entities/fajr_session_response.dart';
import '../entities/fajr_user_profile.dart';

abstract interface class FajrCompanionsRepository {
  Future<FajrUserProfile> ensureProfile();
  Stream<List<FajrFriendRequest>> watchIncomingFriendRequests();
  Stream<List<FajrFriendRequest>> watchOutgoingFriendRequests();
  Stream<List<FajrUserProfile>> watchFriends();
  Stream<List<Map<String, dynamic>>> watchGroupInvitations();
  Stream<List<FajrCircle>> watchMyCircles();
  Stream<FajrCircle?> watchCircle(String circleId);
  Stream<List<FajrGroupMember>> watchCircleMembers(String circleId);
  Stream<List<FajrSessionResponse>> watchSessionResponses(String sessionId);
  Stream<FajrSessionResponse?> watchMySessionResponse(String sessionId);
  Stream<FajrSessionResponse?> watchMemberSessionResponse(
    String sessionId,
    String memberUid,
  );
  Stream<List<String>> watchRecentSessionIds(String circleId);

  Future<void> sendFriendRequest(String username);
  Future<void> respondToFriendRequest(String requestId, {required bool accept});
  Future<void> removeFriend(String friendUid);
  Future<void> blockUser(String userUid);

  Future<String> createCircle({required String name, String description = ''});
  Future<String> createGroupInvitation({
    required String circleId,
    required String friendUid,
  });
  Future<String> createInviteCode(String circleId);
  Future<void> requestJoinByInviteCode(String code);
  Future<void> respondToGroupInvitation(
    String invitationId, {
    required bool accept,
  });
  Future<void> updateMemberConsent({
    required String circleId,
    required bool alerts,
    required bool shareStatus,
    required bool retries,
  });
  Future<void> updateCircleSettings({
    required String circleId,
    required Map<String, bool> settings,
  });
  Future<void> leaveCircle(String circleId);
  Future<void> removeCircleMember(String circleId, String memberUid);

  Future<void> saveSchedule(
    FajrSchedule schedule, {
    required List<DateTime> upcomingTriggers,
  });
  Stream<FajrSchedule?> watchSchedule(String circleId);
  Future<void> recordSessionResponse({
    required String sessionId,
    required FajrResponseStatus status,
  });
  Future<void> markSessionOpened(String sessionId);
  Future<bool> sendTestReminder(String circleId);
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  });
  Future<void> unregisterDeviceToken(String token);
}
