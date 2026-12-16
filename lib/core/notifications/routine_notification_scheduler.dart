import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/intelligent_reminders/domain/entities/prayer_quiet_window.dart';
import '../../features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import '../../features/intelligent_reminders/domain/entities/routine_pattern.dart';
import '../../features/intelligent_reminders/domain/entities/routine_reminder_candidate.dart';
import '../../features/intelligent_reminders/domain/use_cases/plan_routine_reminders.dart';

/// Platform boundary for routine reminders only.
///
/// Every notification id and channel used by this gateway belongs exclusively
/// to routine reminders. Other app notifications (prayer, Quran, music) are
/// never touched.
abstract interface class RoutineNotificationGateway {
  Future<bool> areNotificationsEnabled();
  Future<int> androidSdkInt();
  Future<bool> requestPermission();
  Future<bool> openNotificationSettings();
  Future<void> showActivationTest();
  Future<void> reschedule({
    required Iterable<RoutinePattern> patterns,
    Iterable<PrayerQuietWindow> prayerWindows = const [],
  });
  Future<void> cancelRoutineNotifications({bool includeTest = false});
}

class RoutineNotificationScheduler implements RoutineNotificationGateway {
  RoutineNotificationScheduler._();

  static final instance = RoutineNotificationScheduler._();
  static const _channelName = 'com.example.mujahid/routine_notifications';
  static const _logPrefix = '[RoutineReminders]';
  static const _firstScheduledId = 41000;
  static const _activationTestId = 41090;
  static const _daysToSchedule = 7;
  static const _maxRemindersPerDay = 3;
  static const _androidIcon = 'ic_stat_mujahid';
  static const routineChannelId = 'routine_reminders';
  static const routineChannelName = 'تذكيرات الروتين';
  static const routineChannelDescription = 'تذكيرات هادئة حسب روتينك';

  final _plugin = FlutterLocalNotificationsPlugin();
  static const _androidChannel = MethodChannel(_channelName);
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    debugPrint('$_logPrefix initializing local notifications');
    tz_data.initializeTimeZones();
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
      debugPrint('$_logPrefix local timezone: ${timezone.identifier}');
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix timezone lookup failed, using default timezone: '
        '$error\n$stackTrace',
      );
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
    debugPrint('$_logPrefix local notifications initialized');
  }

  @override
  Future<int> androidSdkInt() async {
    if (defaultTargetPlatform != TargetPlatform.android) return 0;
    try {
      debugPrint('$_logPrefix MethodChannel invoked: $_channelName#getAndroidSdkInt');
      final sdkInt = await _androidChannel.invokeMethod<int>('getAndroidSdkInt');
      debugPrint('$_logPrefix android sdk: ${sdkInt ?? 0}');
      return sdkInt ?? 0;
    } on PlatformException catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix getAndroidSdkInt failed: $error\n$stackTrace',
      );
      return 0;
    } on MissingPluginException catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix getAndroidSdkInt missing plugin: $error\n$stackTrace',
      );
      return 0;
    }
  }

  @override
  Future<bool> requestPermission() async {
    debugPrint('$_logPrefix permission request started');
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      try {
        final granted = await android?.requestNotificationsPermission();
        debugPrint(
          '$_logPrefix runtime notification permission result: ${granted ?? false}',
        );
        return granted ?? false;
      } on PlatformException catch (error, stackTrace) {
        debugPrint(
          '$_logPrefix runtime notification permission failed: '
          '$error\n$stackTrace',
        );
        return false;
      }
    }

    await initialize();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final iosAllowed = await ios?.requestPermissions(
      alert: true,
      badge: false,
      sound: true,
    );
    debugPrint(
      '$_logPrefix iOS notification permission result: ${iosAllowed ?? false}',
    );
    return iosAllowed ?? false;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        debugPrint(
          '$_logPrefix MethodChannel invoked: '
          '$_channelName#areNotificationsEnabled',
        );
        final enabled = await _androidChannel.invokeMethod<bool>(
          'areNotificationsEnabled',
        );
        debugPrint(
          '$_logPrefix current notification permission: enabled=${enabled ?? false}',
        );
        return enabled ?? false;
      } on PlatformException catch (error, stackTrace) {
        debugPrint(
          '$_logPrefix areNotificationsEnabled failed: $error\n$stackTrace',
        );
        return false;
      } on MissingPluginException catch (error, stackTrace) {
        debugPrint(
          '$_logPrefix areNotificationsEnabled missing plugin: '
          '$error\n$stackTrace',
        );
        return false;
      }
    }

    await initialize();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final permissions = await ios?.checkPermissions();
    final enabled = permissions?.isEnabled ?? true;
    debugPrint('$_logPrefix current notification permission: enabled=$enabled');
    return enabled;
  }

  @override
  Future<bool> openNotificationSettings() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        debugPrint(
          '$_logPrefix MethodChannel invoked: '
          '$_channelName#openAppNotificationSettings',
        );
        final opened = await _androidChannel.invokeMethod<bool>(
          'openAppNotificationSettings',
        );
        debugPrint(
          '$_logPrefix routine notification settings opened: ${opened ?? false}',
        );
        return opened ?? false;
      } on PlatformException catch (error, stackTrace) {
        debugPrint(
          '$_logPrefix openAppNotificationSettings failed: '
          '$error\n$stackTrace',
        );
        return false;
      } on MissingPluginException catch (error, stackTrace) {
        debugPrint(
          '$_logPrefix openAppNotificationSettings missing plugin: '
          '$error\n$stackTrace',
        );
        return false;
      }
    }

    try {
      final opened = await _plugin.openAppNotificationSettings();
      debugPrint(
        '$_logPrefix routine notification settings opened: ${opened ?? false}',
      );
      return opened ?? false;
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix openAppNotificationSettings failed: $error\n$stackTrace',
      );
      return false;
    }
  }

  @override
  Future<void> showActivationTest() async {
    await initialize();
    debugPrint(
      '$_logPrefix showing test notification: id=$_activationTestId '
      'channel=$routineChannelId',
    );
    await _plugin.show(
      id: _activationTestId,
      title: 'مجاهد يتعلم روتينك',
      body: 'بدأنا نتعلم أوقات وردك بهدوء 🤍',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          routineChannelId,
          routineChannelName,
          channelDescription: routineChannelDescription,
          icon: _androidIcon,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      ),
      payload: 'routine_activation_test',
    );
    debugPrint('$_logPrefix test notification shown: id=$_activationTestId');
  }

  @override
  Future<void> reschedule({
    required Iterable<RoutinePattern> patterns,
    Iterable<PrayerQuietWindow> prayerWindows = const [],
  }) async {
    await initialize();
    final patternList = patterns.toList(growable: false);
    final windows = prayerWindows.toList(growable: false);
    debugPrint(
      '$_logPrefix rescheduling routine notifications: '
      'patterns=${patternList.length}, eligible='
      '${patternList.where((pattern) => pattern.isEligible).length}, '
      'prayerWindows=${windows.length}',
    );
    await _cancelScheduledRoutineNotifications();
    final planner = const PlanRoutineReminders(maxPerDay: _maxRemindersPerDay);
    final now = DateTime.now();
    var scheduledCount = 0;
    for (var day = 0; day < _daysToSchedule; day++) {
      final reference = DateTime(now.year, now.month, now.day + day);
      final candidates = planner(
        patterns: patternList,
        now: reference,
        prayerWindows: windows,
      );
      for (var index = 0; index < candidates.length; index++) {
        final candidate = candidates[index];
        if (!candidate.scheduledAt.isAfter(now)) continue;
        final id = _firstScheduledId + day * 10 + index;
        await _scheduleCandidate(id: id, candidate: candidate);
        scheduledCount++;
      }
    }
    debugPrint(
      '$_logPrefix routine notifications scheduled: count=$scheduledCount',
    );
  }

  /// Cancels only ids owned by routine reminders.
  ///
  /// Never calls [FlutterLocalNotificationsPlugin.cancelAll], so prayer, Quran,
  /// music, and every other app notification stay untouched.
  @override
  Future<void> cancelRoutineNotifications({bool includeTest = false}) async {
    debugPrint(
      '$_logPrefix cancelling routine notification ids only: '
      'scheduled=($_firstScheduledId..${_lastScheduledId()}), '
      'includeTest=$includeTest',
    );
    await _cancelScheduledRoutineNotifications();
    if (includeTest) {
      await _plugin.cancel(id: _activationTestId);
      debugPrint(
        '$_logPrefix cancelled routine activation test: id=$_activationTestId',
      );
    }
  }

  Future<void> _cancelScheduledRoutineNotifications() async {
    for (var day = 0; day < _daysToSchedule; day++) {
      for (var index = 0; index < _maxRemindersPerDay; index++) {
        await _plugin.cancel(id: _firstScheduledId + day * 10 + index);
      }
    }
  }

  int _lastScheduledId() =>
      _firstScheduledId + (_daysToSchedule - 1) * 10 + (_maxRemindersPerDay - 1);

  Future<void> _scheduleCandidate({
    required int id,
    required RoutineReminderCandidate candidate,
  }) async {
    final scheduled = tz.TZDateTime.from(candidate.scheduledAt, tz.local);
    final copy = _copyFor(candidate.activityType);
    await _plugin.zonedSchedule(
      id: id,
      title: copy.title,
      body: copy.body,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          routineChannelId,
          routineChannelName,
          channelDescription: routineChannelDescription,
          icon: _androidIcon,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: candidate.activityType.value,
    );
    debugPrint(
      '$_logPrefix scheduled routine notification: id=$id, '
      'type=${candidate.activityType.value}, at=${scheduled.toIso8601String()}',
    );
  }

  ({String title, String body}) _copyFor(RoutineActivityType type) =>
      switch (type) {
        RoutineActivityType.adhkar => (
          title: 'حان وقت وردك',
          body: 'تحب تعمل أذكارك المعتادة؟',
        ),
        RoutineActivityType.tasbih => (
          title: 'وقت التسبيح',
          body: 'تحب تكمل تسبيحتك المعتادة؟',
        ),
        RoutineActivityType.quran => (
          title: 'وقت ورد القرآن',
          body: 'تحب تقرأ وردك المعتاد؟',
        ),
      };
}
