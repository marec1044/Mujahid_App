import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/notifications/routine_notification_scheduler.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/prayer_quiet_window.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_pattern.dart';
import 'package:mujahid/features/intelligent_reminders/presentation/state/routine_enable_controller.dart';

class _FakeNotifications implements RoutineNotificationGateway {
  _FakeNotifications({
    required this.enabled,
    required this.sdkInt,
    this.runtimePermissionResult = false,
    this.openSettingsResult = true,
    this.throwOnTest = false,
  });

  bool enabled;
  int sdkInt;
  bool runtimePermissionResult;
  bool openSettingsResult;
  bool throwOnTest;

  int permissionChecks = 0;
  int sdkChecks = 0;
  int runtimeRequests = 0;
  int openSettingsCalls = 0;
  int testNotifications = 0;
  int rescheduleCalls = 0;
  int cancelCalls = 0;

  @override
  Future<bool> areNotificationsEnabled() async {
    permissionChecks++;
    return enabled;
  }

  @override
  Future<int> androidSdkInt() async {
    sdkChecks++;
    return sdkInt;
  }

  @override
  Future<bool> requestPermission() async {
    runtimeRequests++;
    if (runtimePermissionResult) enabled = true;
    return runtimePermissionResult;
  }

  @override
  Future<bool> openNotificationSettings() async {
    openSettingsCalls++;
    return openSettingsResult;
  }

  @override
  Future<void> showActivationTest() async {
    testNotifications++;
    if (throwOnTest) throw StateError('test notification failed');
  }

  @override
  Future<void> reschedule({
    required Iterable<RoutinePattern> patterns,
    Iterable<PrayerQuietWindow> prayerWindows = const [],
  }) async {
    rescheduleCalls++;
  }

  @override
  Future<void> cancelRoutineNotifications({bool includeTest = false}) async {
    cancelCalls++;
  }
}

class _Harness {
  _Harness({
    required bool enabled,
    required int sdkInt,
    bool runtimePermissionResult = false,
    bool openSettingsResult = true,
    bool throwOnTest = false,
  }) : notifications = _FakeNotifications(
         enabled: enabled,
         sdkInt: sdkInt,
         runtimePermissionResult: runtimePermissionResult,
         openSettingsResult: openSettingsResult,
         throwOnTest: throwOnTest,
       ) {
    controller = RoutineEnableController(
      notifications: notifications,
      setEnabled: (value) async => enabledValues.add(value),
      refreshReminders: ({required bool enabled}) async {
        refreshValues.add(enabled);
        if (enabled) {
          await notifications.reschedule(patterns: const []);
        } else {
          await notifications.cancelRoutineNotifications(includeTest: true);
        }
      },
    );
  }

  final _FakeNotifications notifications;
  late final RoutineEnableController controller;
  final List<bool> enabledValues = [];
  final List<bool> refreshValues = [];
}

void main() {
  test('Android 12 opens settings directly and enables only after resume', () async {
    final harness = _Harness(enabled: false, sdkInt: 31);

    final start = await harness.controller.startEnable();

    expect(start, RoutineEnableOutcome.awaitingSettings);
    expect(harness.notifications.runtimeRequests, 0);
    expect(harness.notifications.openSettingsCalls, 1);
    expect(harness.enabledValues, isEmpty);
    expect(harness.notifications.testNotifications, 0);
    expect(harness.notifications.rescheduleCalls, 0);
    expect(harness.controller.waitingForSettings, isTrue);

    harness.notifications.enabled = true;
    final resumed = await harness.controller.handleAppResumed();

    expect(resumed, RoutineEnableOutcome.enabled);
    expect(harness.enabledValues, [true]);
    expect(harness.notifications.testNotifications, 1);
    expect(harness.refreshValues, [true]);
    expect(harness.notifications.rescheduleCalls, 1);
    expect(harness.controller.waitingForSettings, isFalse);
  });

  test('Android 12 returning without allowing turns toggle off', () async {
    final harness = _Harness(enabled: false, sdkInt: 31);

    await harness.controller.startEnable();
    final resumed = await harness.controller.handleAppResumed();

    expect(resumed, RoutineEnableOutcome.denied);
    expect(harness.enabledValues, [false]);
    expect(harness.refreshValues, [false]);
    expect(harness.notifications.cancelCalls, 1);
    expect(harness.notifications.testNotifications, 0);
    expect(harness.notifications.rescheduleCalls, 0);
  });

  test('Android 13 requests runtime permission and skips settings if granted', () async {
    final harness = _Harness(
      enabled: false,
      sdkInt: 33,
      runtimePermissionResult: true,
    );

    final outcome = await harness.controller.startEnable();

    expect(outcome, RoutineEnableOutcome.enabled);
    expect(harness.notifications.runtimeRequests, 1);
    expect(harness.notifications.openSettingsCalls, 0);
    expect(harness.enabledValues, [true]);
    expect(harness.notifications.testNotifications, 1);
    expect(harness.notifications.rescheduleCalls, 1);
  });

  test('Android 13 opens settings after runtime permission is denied', () async {
    final harness = _Harness(
      enabled: false,
      sdkInt: 33,
      runtimePermissionResult: false,
    );

    final outcome = await harness.controller.startEnable();

    expect(outcome, RoutineEnableOutcome.awaitingSettings);
    expect(harness.notifications.runtimeRequests, 1);
    expect(harness.notifications.openSettingsCalls, 1);
    expect(harness.enabledValues, isEmpty);
    expect(harness.notifications.testNotifications, 0);
  });

  test('does not open settings or request permission when already allowed', () async {
    final harness = _Harness(enabled: true, sdkInt: 31);

    final outcome = await harness.controller.startEnable();

    expect(outcome, RoutineEnableOutcome.enabled);
    expect(harness.notifications.sdkChecks, 0);
    expect(harness.notifications.runtimeRequests, 0);
    expect(harness.notifications.openSettingsCalls, 0);
    expect(harness.enabledValues, [true]);
    expect(harness.notifications.testNotifications, 1);
    expect(harness.notifications.rescheduleCalls, 1);
  });

  test('settings failure keeps toggle off and never shows test', () async {
    final harness = _Harness(
      enabled: false,
      sdkInt: 31,
      openSettingsResult: false,
    );

    final outcome = await harness.controller.startEnable();

    expect(outcome, RoutineEnableOutcome.failed);
    expect(harness.enabledValues, [false]);
    expect(harness.refreshValues, [false]);
    expect(harness.notifications.testNotifications, 0);
    expect(harness.controller.waitingForSettings, isFalse);
  });

  test('test notification failure does not prevent scheduling', () async {
    final harness = _Harness(
      enabled: true,
      sdkInt: 31,
      throwOnTest: true,
    );

    final outcome = await harness.controller.startEnable();

    expect(outcome, RoutineEnableOutcome.enabled);
    expect(harness.enabledValues, [true]);
    expect(harness.notifications.testNotifications, 1);
    expect(harness.notifications.rescheduleCalls, 1);
  });

  test('resume is ignored when not waiting for settings', () async {
    final harness = _Harness(enabled: false, sdkInt: 31);

    final outcome = await harness.controller.handleAppResumed();

    expect(outcome, RoutineEnableOutcome.ignored);
    expect(harness.notifications.permissionChecks, 0);
    expect(harness.enabledValues, isEmpty);
    expect(harness.notifications.testNotifications, 0);
  });
}
