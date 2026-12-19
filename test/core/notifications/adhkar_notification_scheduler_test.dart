import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/core/notifications/adhkar_notification_scheduler.dart';
import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';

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
}
