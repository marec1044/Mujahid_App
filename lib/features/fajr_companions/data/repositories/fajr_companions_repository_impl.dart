import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/fajr_circle.dart';
import '../../domain/entities/fajr_friend_request.dart';
import '../../domain/entities/fajr_group_member.dart';
import '../../domain/entities/fajr_schedule.dart';
import '../../domain/entities/fajr_session_response.dart';
import '../../domain/entities/fajr_user_profile.dart';
import '../../domain/repositories/fajr_companions_repository.dart';

class FajrCompanionsRepositoryImpl implements FajrCompanionsRepository {
  FajrCompanionsRepositoryImpl({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions =
           functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1'),
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before using Fajr groups.');
    return user.uid;
  }

  Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, dynamic> data = const {},
  ]) async {
    try {
      final result = await _functions.httpsCallable(name).call(data);
      return Map<String, dynamic>.from(result.data as Map? ?? const {});
    } on FirebaseFunctionsException catch (error) {
      throw FajrRemoteException(_messageFor(error.code));
    } on FirebaseException catch (error) {
      throw FajrRemoteException(_messageFor(error.code));
    }
  }

  @override
  Future<FajrUserProfile> ensureProfile() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before using Fajr groups.');
    final current = _auth.currentUser ?? user;
    final preferences = await SharedPreferences.getInstance();
    final cachedUsername = preferences.getString(
      'fajr_username_${current.uid}',
    );
    if (cachedUsername != null) {
      return FajrUserProfile(
        uid: current.uid,
        username: cachedUsername,
        displayName:
            preferences.getString('fajr_display_name_${current.uid}') ??
            current.displayName ??
            'مستخدم مجاهد',
        photoUrl:
            preferences.getString('fajr_photo_url_${current.uid}') ??
            current.photoURL,
      );
    }
    Map<String, dynamic> data;
    try {
      data = await _call('ensureFajrProfile', {
        'displayName': current.displayName?.trim().isNotEmpty == true
            ? current.displayName!.trim()
            : 'مستخدم مجاهد',
        'photoUrl': current.photoURL,
      });
      await preferences.setString(
        'fajr_username_${current.uid}',
        data['username'] as String,
      );
      await preferences.setString(
        'fajr_display_name_${current.uid}',
        data['displayName'] as String,
      );
      final photoUrl = data['photoUrl'] as String?;
      if (photoUrl != null) {
        await preferences.setString('fajr_photo_url_${current.uid}', photoUrl);
      }
    } on FajrRemoteException {
      data = {
        'username': preferences.getString('fajr_username_${current.uid}') ?? '',
        'displayName':
            preferences.getString('fajr_display_name_${current.uid}') ??
            current.displayName ??
            'مستخدم مجاهد',
        'photoUrl':
            preferences.getString('fajr_photo_url_${current.uid}') ??
            current.photoURL,
      };
    }
    return FajrUserProfile(
      uid: current.uid,
      username: data['username'] as String,
      displayName: data['displayName'] as String,
      photoUrl: data['photoUrl'] as String?,
    );
  }

  @override
  Stream<List<FajrFriendRequest>> watchIncomingFriendRequests() => _firestore
      .collection('friendRequests')
      .where('toUid', isEqualTo: _uid)
      .where('status', isEqualTo: 'pending')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(_friendRequest).toList());

  @override
  Stream<List<FajrFriendRequest>> watchOutgoingFriendRequests() => _firestore
      .collection('friendRequests')
      .where('fromUid', isEqualTo: _uid)
      .where('status', isEqualTo: 'pending')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(_friendRequest).toList());

  @override
  Stream<List<FajrUserProfile>> watchFriends() => _firestore
      .collection('friendships')
      .where('memberUids', arrayContains: _uid)
      .snapshots()
      .asyncMap((snapshot) async {
        final friendIds = snapshot.docs
            .map((doc) => List<String>.from(doc.data()['memberUids'] as List))
            .map((ids) => ids.firstWhere((id) => id != _uid))
            .toList(growable: false);
        final profiles = await Future.wait(
          friendIds.map((id) => _firestore.collection('users').doc(id).get()),
        );
        return profiles
            .where((doc) => doc.exists && doc.data() != null)
            .map((doc) => _profile(doc.id, doc.data()!))
            .toList(growable: false);
      });

  @override
  Stream<List<Map<String, dynamic>>> watchGroupInvitations() => _firestore
      .collection('groupInvitations')
      .where('toUid', isEqualTo: _uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .where(
              (doc) =>
                  ['pending', 'joinRequest'].contains(doc.data()['status']),
            )
            .map((doc) => {'id': doc.id, ...doc.data()})
            .toList(growable: false),
      );

  @override
  Stream<List<FajrCircle>> watchMyCircles() => _firestore
      .collection('fajrGroups')
      .where('memberUids', arrayContains: _uid)
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => _circle(doc.id, doc.data()))
            .toList(growable: false),
      );

  @override
  Stream<FajrCircle?> watchCircle(String circleId) => _firestore
      .collection('fajrGroups')
      .doc(circleId)
      .snapshots()
      .map((doc) => doc.exists ? _circle(doc.id, doc.data()!) : null);

  @override
  Stream<List<FajrGroupMember>> watchCircleMembers(String circleId) =>
      _firestore
          .collection('fajrGroups')
          .doc(circleId)
          .collection('members')
          .orderBy('joinedAt')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _member(doc.id, doc.data()))
                .toList(growable: false),
          );

  @override
  Stream<List<FajrSessionResponse>> watchSessionResponses(String sessionId) =>
      _firestore
          .collection('fajrSessions')
          .doc(sessionId)
          .collection('responses')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _sessionResponse(doc.id, doc.data()))
                .toList(growable: false),
          );

  @override
  Stream<FajrSessionResponse?> watchMySessionResponse(String sessionId) =>
      watchMemberSessionResponse(sessionId, _uid);

  @override
  Stream<FajrSessionResponse?> watchMemberSessionResponse(
    String sessionId,
    String memberUid,
  ) => _firestore
      .collection('fajrSessions')
      .doc(sessionId)
      .collection('responses')
      .doc(memberUid)
      .snapshots()
      .map((doc) => doc.exists ? _sessionResponse(doc.id, doc.data()!) : null);

  @override
  Stream<List<String>> watchRecentSessionIds(String circleId) => _firestore
      .collection('fajrSessions')
      .where('groupId', isEqualTo: circleId)
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => doc.id).toList(growable: false),
      );

  @override
  Future<void> sendFriendRequest(String username) async {
    await _call('sendFajrFriendRequest', {'username': username.trim()});
  }

  @override
  Future<void> respondToFriendRequest(
    String requestId, {
    required bool accept,
  }) async {
    await _call('respondToFajrFriendRequest', {
      'requestId': requestId,
      'accept': accept,
    });
  }

  @override
  Future<void> removeFriend(String friendUid) async {
    await _call('removeFajrFriend', {'friendUid': friendUid});
  }

  @override
  Future<void> blockUser(String userUid) async {
    await _call('blockFajrUser', {'userUid': userUid});
  }

  @override
  Future<String> createCircle({
    required String name,
    String description = '',
  }) async {
    final result = await _call('createFajrGroup', {
      'name': name.trim(),
      'description': description.trim(),
    });
    return result['groupId'] as String;
  }

  @override
  Future<String> createGroupInvitation({
    required String circleId,
    required String friendUid,
  }) async {
    final result = await _call('inviteFriendToFajrGroup', {
      'groupId': circleId,
      'friendUid': friendUid,
    });
    return result['invitationId'] as String;
  }

  @override
  Future<String> createInviteCode(String circleId) async {
    final result = await _call('createFajrGroupInviteCode', {
      'groupId': circleId,
    });
    return result['code'] as String;
  }

  @override
  Future<void> requestJoinByInviteCode(String code) async {
    await _call('requestToJoinFajrGroup', {'code': code.trim()});
  }

  @override
  Future<void> respondToGroupInvitation(
    String invitationId, {
    required bool accept,
  }) async {
    await _call('respondToFajrGroupInvitation', {
      'invitationId': invitationId,
      'accept': accept,
    });
  }

  @override
  Future<void> updateMemberConsent({
    required String circleId,
    required bool alerts,
    required bool shareStatus,
    required bool retries,
  }) async {
    await _call('updateFajrGroupConsent', {
      'groupId': circleId,
      'consentToAlerts': alerts,
      'consentToStatusSharing': shareStatus,
      'consentToRetries': retries,
    });
  }

  @override
  Future<void> updateCircleSettings({
    required String circleId,
    required Map<String, bool> settings,
  }) async {
    await _call('updateFajrGroupSettings', {
      'groupId': circleId,
      'settings': settings,
    });
  }

  @override
  Future<void> leaveCircle(String circleId) async {
    await _call('leaveFajrGroup', {'groupId': circleId});
  }

  @override
  Future<void> removeCircleMember(String circleId, String memberUid) async {
    await _call('removeFajrGroupMember', {
      'groupId': circleId,
      'memberUid': memberUid,
    });
  }

  @override
  Future<void> saveSchedule(
    FajrSchedule schedule, {
    required List<DateTime> upcomingTriggers,
  }) async {
    await _call('saveFajrSchedule', {
      'groupId': schedule.groupId,
      'enabled': schedule.enabled,
      'localNotificationEnabled': schedule.localNotificationEnabled,
      'offsetMinutes': schedule.offsetMinutes,
      'repeatDays': schedule.repeatDays,
      'timeZone': schedule.timeZone,
      'calculationMethod': schedule.calculationMethod,
      'retryCount': schedule.retryCount,
      'retryIntervalMinutes': schedule.retryIntervalMinutes,
      'sessionWindowMinutes': schedule.sessionWindowMinutes,
      'upcomingTriggers': upcomingTriggers
          .map((date) => date.toUtc().millisecondsSinceEpoch)
          .toList(growable: false),
    });
  }

  @override
  Stream<FajrSchedule?> watchSchedule(String circleId) => _firestore
      .collection('fajrSchedules')
      .where('ownerUid', isEqualTo: _uid)
      .where('groupId', isEqualTo: circleId)
      .limit(1)
      .snapshots()
      .map((snapshot) {
        if (snapshot.docs.isEmpty) return null;
        final doc = snapshot.docs.first;
        final data = doc.data();
        return FajrSchedule(
          id: doc.id,
          groupId: data['groupId'] as String,
          ownerUid: data['ownerUid'] as String,
          enabled: data['enabled'] as bool? ?? false,
          localNotificationEnabled:
              data['localNotificationEnabled'] as bool? ?? false,
          offsetMinutes: data['offsetMinutes'] as int? ?? 0,
          repeatDays: List<int>.from(data['repeatDays'] as List? ?? const []),
          timeZone: data['timeZone'] as String? ?? 'UTC',
          calculationMethod: data['calculationMethod'] as String? ?? 'egyptian',
          retryCount: data['retryCount'] as int? ?? 0,
          retryIntervalMinutes: data['retryIntervalMinutes'] as int? ?? 10,
          sessionWindowMinutes: data['sessionWindowMinutes'] as int? ?? 45,
          nextTriggerAt: _dateTime(data['nextTriggerAt']),
        );
      });

  @override
  Future<void> recordSessionResponse({
    required String sessionId,
    required FajrResponseStatus status,
  }) async {
    await _call('respondToFajrSession', {
      'sessionId': sessionId,
      'response': status.name,
    });
  }

  @override
  Future<void> markSessionOpened(String sessionId) async {
    await recordSessionResponse(
      sessionId: sessionId,
      status: FajrResponseStatus.reminderOpened,
    );
  }

  @override
  Future<bool> sendTestReminder(String circleId) async {
    final result = await _call('sendFajrTestReminder', {'groupId': circleId});
    return result['sent'] as bool? ?? false;
  }

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {
    await _firestore
        .collection('users')
        .doc(_uid)
        .collection('devices')
        .doc(token)
        .set({
          'token': token,
          'platform': platform,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  @override
  Future<void> unregisterDeviceToken(String token) async {
    await _firestore
        .collection('users')
        .doc(_uid)
        .collection('devices')
        .doc(token)
        .delete();
  }

  FajrFriendRequest _friendRequest(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return FajrFriendRequest(
      id: doc.id,
      fromUid: data['fromUid'] as String? ?? '',
      toUid: data['toUid'] as String? ?? '',
      fromName: data['fromName'] as String? ?? 'مستخدم مجاهد',
      fromUsername: data['fromUsername'] as String? ?? '',
      toName: data['toName'] as String? ?? 'مستخدم مجاهد',
      createdAt: _dateTime(data['createdAt']) ?? DateTime.now(),
      status: data['status'] as String? ?? 'pending',
    );
  }

  FajrUserProfile _profile(String uid, Map<String, dynamic> data) =>
      FajrUserProfile(
        uid: uid,
        username: data['username'] as String? ?? '',
        displayName: data['displayName'] as String? ?? 'مستخدم مجاهد',
        photoUrl: data['photoUrl'] as String?,
      );

  FajrCircle _circle(String id, Map<String, dynamic> data) => FajrCircle(
    id: id,
    name: data['name'] as String? ?? 'مجموعة الفجر',
    description: data['description'] as String? ?? '',
    ownerUserId: data['ownerUid'] as String? ?? '',
    memberUserIds: List<String>.from(data['memberUids'] as List? ?? const []),
    createdAt: _dateTime(data['createdAt']) ?? DateTime.now(),
  );

  FajrGroupMember _member(String uid, Map<String, dynamic> data) =>
      FajrGroupMember(
        uid: uid,
        displayName: data['displayName'] as String? ?? 'عضو',
        username: data['username'] as String? ?? '',
        role: data['role'] as String? ?? 'member',
        consentToAlerts: data['consentToAlerts'] as bool? ?? false,
        consentToStatusSharing:
            data['consentToStatusSharing'] as bool? ?? false,
        consentToRetries: data['consentToRetries'] as bool? ?? false,
        active: data['active'] as bool? ?? false,
      );

  FajrSessionResponse _sessionResponse(String uid, Map<String, dynamic> data) {
    final value = data['responseStatus'] as String? ?? 'notificationSent';
    final status = FajrResponseStatus.values.firstWhere(
      (entry) => entry.name == value,
      orElse: () => FajrResponseStatus.notificationSent,
    );
    return FajrSessionResponse(
      uid: uid,
      displayName: data['displayName'] as String? ?? 'عضو',
      status: status,
      attemptCount: data['attemptCount'] as int? ?? 0,
      updatedAt: _dateTime(data['respondedAt'] ?? data['lastAttemptAt']),
    );
  }

  DateTime? _dateTime(Object? value) => switch (value) {
    Timestamp timestamp => timestamp.toDate(),
    DateTime date => date,
    int millis => DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
    _ => null,
  };

  String _messageFor(String code) => switch (code) {
    'unauthenticated' => 'سجّل الدخول أولًا لإكمال هذه الخطوة.',
    'permission-denied' => 'ليست لديك صلاحية لتنفيذ هذا الإجراء.',
    'not-found' => 'لم نعثر على هذا الحساب أو المجموعة.',
    'already-exists' => 'هذا الطلب أو العنصر موجود بالفعل.',
    'resource-exhausted' => 'وصلت إلى الحد المسموح. حاول لاحقًا.',
    'failed-precondition' => 'لا يمكن إكمال الإجراء بالحالة الحالية.',
    'unavailable' || 'deadline-exceeded' =>
      'الخدمة غير متاحة الآن. تحقّق من اتصال الإنترنت وحاول مجددًا.',
    _ => 'تعذر إكمال الإجراء. حاول مرة أخرى.',
  };
}

class FajrRemoteException implements Exception {
  const FajrRemoteException(this.message);
  final String message;

  @override
  String toString() => message;
}
