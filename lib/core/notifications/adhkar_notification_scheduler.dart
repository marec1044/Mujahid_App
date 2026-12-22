import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'routine_notification_scheduler.dart';

/// Android owns durable alarms and selects content at delivery time, so reminders
/// continue while Flutter is closed without queueing hundreds of notifications.
class AdhkarNotificationScheduler {
  AdhkarNotificationScheduler({MethodChannel? channel})
    : _channel =
          channel ??
          const MethodChannel('com.example.mujahid/adhkar_reminders');

  static final instance = AdhkarNotificationScheduler();
  final MethodChannel _channel;

  Future<void> apply(
    AdhkarScheduleStore store, {
    bool requestPermission = false,
  }) async {
    final active =
        store.enabled || store.generalEnabled || store.salawatEnabled;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      if (active && requestPermission) {
        throw StateError('تذكيرات الأذكار متاحة حاليًا على أندرويد فقط.');
      }
      return;
    }
    var allowed = await RoutineNotificationScheduler.instance
        .areNotificationsEnabled();
    if (active && !allowed && requestPermission) {
      allowed =
          await FlutterLocalNotificationsPlugin()
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
      if (!allowed) {
        throw StateError('اسمح بالإشعارات من إعدادات الجهاز لتفعيل التذكيرات.');
      }
    }
    await _channel.invokeMethod<void>('configure', {
      'enabled': store.enabled && allowed,
      'generalEnabled': store.generalEnabled && allowed,
      'morningTime': store.morningTime,
      'eveningTime': store.eveningTime,
      'startTime': store.startTime,
      'endTime': store.endTime,
      'intervalMinutes': store.intervalMinutes,
      'salawatEnabled': store.salawatEnabled && allowed,
      'salawatIntervalMinutes': store.salawatIntervalMinutes,
    });
  }
}
