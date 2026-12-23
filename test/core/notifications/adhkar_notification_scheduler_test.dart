import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/core/notifications/adhkar_notification_scheduler.dart';
import 'package:mujahid/core/notifications/routine_notification_scheduler.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';

class _Permissions implements RoutineNotificationGateway {
  bool allowed = false;
  bool grantOnRequest = false;
  int requests = 0;

  @override
  Future<bool> areNotificationsEnabled() async => allowed;
  @override
  Future<bool> requestPermission() async {
    requests++;
    allowed = grantOnRequest;
    return allowed;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.mujahid/adhkar_reminders');
  const permissions = MethodChannel(
    'com.example.mujahid/routine_notifications',
  );
  final calls = <MethodCall>[];
  var allowed = true;
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    allowed = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      })
      ..setMockMethodCallHandler(permissions, (call) async => allowed);
    AdhkarScheduleStore.instance.onScheduleChanged = null;
    await AdhkarScheduleStore.instance.load();
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, null)
      ..setMockMethodCallHandler(permissions, null);
  });
  test('passes times and cadence to durable native scheduler', () async {
    await AdhkarNotificationScheduler(
      channel: channel,
    ).apply(AdhkarScheduleStore.instance);
    expect(calls.single.method, 'configure');
    expect(calls.single.arguments, containsPair('startTime', '06:00'));
    expect(calls.single.arguments, containsPair('endTime', '22:00'));
    expect(calls.single.arguments, containsPair('intervalMinutes', 30));
  });
  test(
    'revoked permission cancels native alarms without changing preferences',
    () async {
      allowed = false;
      await AdhkarNotificationScheduler(
        channel: channel,
      ).apply(AdhkarScheduleStore.instance);
      expect(calls.single.arguments, containsPair('enabled', false));
      expect(calls.single.arguments, containsPair('generalEnabled', false));
    },
  );
  test(
    'enabling requests permission and schedules after it is granted',
    () async {
      final permission = _Permissions()..grantOnRequest = true;
      final store = AdhkarScheduleStore.test();
      await store.load();
      await AdhkarNotificationScheduler(
        channel: channel,
        permissions: permission,
      ).apply(store, requestPermission: true);
      expect(permission.requests, 1);
      expect(store.notificationsAllowed, isTrue);
      expect(calls.single.arguments, containsPair('enabled', true));
    },
  );

  test(
    'denied permission leaves reminders unavailable and reports an error',
    () async {
      final permission = _Permissions();
      final store = AdhkarScheduleStore.test();
      await store.load();
      final scheduler = AdhkarNotificationScheduler(
        channel: channel,
        permissions: permission,
      );
      store.onScheduleChanged = (request) =>
          scheduler.apply(store, requestPermission: request);
      await store.setEnabled(true);
      expect(permission.requests, 1);
      expect(store.notificationsAllowed, isFalse);
      expect(store.error, contains('اسمح بالإشعارات'));
      expect(calls.last.arguments, containsPair('enabled', false));
    },
  );
}
