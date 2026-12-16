import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class PrayerNotificationService {
  PrayerNotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const _notificationIdBase = 42000;
  static const _daysToSchedule = 12; // 12 × 5 stays under iOS's 64 limit.
  static const MethodChannel _androidChannel = MethodChannel(
    'com.example.mujahid/prayer_alarms',
  );

  static Future<void> initialize({
    void Function(String route)? onNotificationRoute,
  }) async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    // The app's governorate catalog is Egypt-only. Use Cairo's IANA zone so
    // daylight-saving transitions are applied when future prayers are queued.
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    if (defaultTargetPlatform == TargetPlatform.android &&
        onNotificationRoute != null) {
      _androidChannel.setMethodCallHandler((call) async {
        if (call.method == 'openNotificationRoute' &&
            call.arguments is String) {
          onNotificationRoute(call.arguments as String);
        }
      });
      final initialRoute = await _androidChannel.invokeMethod<String>(
        'getNotificationRoute',
      );
      if (initialRoute != null) onNotificationRoute(initialRoute);
    }
    _initialized = true;
  }

  static Future<bool> requestPermissions() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final allowed = await android.requestNotificationsPermission();
      if (allowed != true) return false;
      final exactAllowed = await android.canScheduleExactNotifications();
      if (exactAllowed != true) await android.requestExactAlarmsPermission();
      return true;
    }

    final darwin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (darwin != null) {
      return await darwin.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  static Future<void> cancelPrayerReminders() async {
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _androidChannel.invokeMethod<void>('cancelPrayerReminders');
    }
    for (var day = 0; day < _daysToSchedule; day++) {
      for (var prayer = 0; prayer < 5; prayer++) {
        await _plugin.cancel(id: _notificationId(day, prayer));
      }
    }
  }

  /// Schedules the five obligatory prayers for the next twelve days.
  /// `prayerTimesByDay` must contain local wall-clock times in Fajr, Sunrise,
  /// Dhuhr, Asr, Maghrib, Isha order; sunrise is intentionally skipped.
  static Future<void> schedulePrayerReminders({
    required List<List<DateTime>> prayerTimesByDay,
    required List<bool> enabledPrayers,
    required int volumePercent,
    required List<String> muadhdhinIdsByPrayer,
  }) async {
    await initialize();
    await cancelPrayerReminders();
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _androidChannel.invokeMethod<void>('schedulePrayerReminders', {
        'prayerTimesByDay': prayerTimesByDay
            .take(30)
            .map(
              (day) => day.map((time) => time.millisecondsSinceEpoch).toList(),
            )
            .toList(),
        'enabledPrayers': enabledPrayers,
        'volumePercent': volumePercent.clamp(0, 100),
        'muadhdhinIdsByPrayer': muadhdhinIdsByPrayer,
      });
      return;
    }
    final exactAllowed = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.canScheduleExactNotifications();
    final scheduleMode = exactAllowed == false
        ? AndroidScheduleMode.inexactAllowWhileIdle
        : AndroidScheduleMode.exactAllowWhileIdle;
    const prayerIndices = [0, 2, 3, 4, 5];
    final now = tz.TZDateTime.now(tz.local);

    for (
      var day = 0;
      day < prayerTimesByDay.length && day < _daysToSchedule;
      day++
    ) {
      final times = prayerTimesByDay[day];
      if (times.length < 6) continue;
      for (var prayer = 0; prayer < prayerIndices.length; prayer++) {
        if (prayer >= enabledPrayers.length || !enabledPrayers[prayer]) {
          continue;
        }
        final time = tz.TZDateTime.from(times[prayerIndices[prayer]], tz.local);
        if (!time.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: _notificationId(day, prayer),
          title: 'حان وقت الصلاة',
          body: 'حان الآن وقت صلاة ${_prayerName(prayer)}',
          scheduledDate: time,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              // Version the channel so Android applies this new sound even if
              // an earlier silent channel already existed on the device.
              'adhan_recording_v1',
              'تنبيهات الصلاة',
              channelDescription: 'تنبيه عند دخول وقت الصلاة',
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              sound: const RawResourceAndroidNotificationSound('adhan'),
              category: AndroidNotificationCategory.alarm,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
              sound: 'default',
            ),
          ),
          androidScheduleMode: scheduleMode,
        );
      }
    }
  }

  static int _notificationId(int day, int prayer) =>
      _notificationIdBase + day * 10 + prayer;

  static String _prayerName(int index) => switch (index) {
    0 => 'الفجر',
    1 => 'الظهر',
    2 => 'العصر',
    3 => 'المغرب',
    _ => 'العشاء',
  };
}
