import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'routine_notification_scheduler.dart';

/// Android owns durable alarms and selects content at delivery time, so reminders
/// continue while Flutter is closed without queueing hundreds of notifications.
class AdhkarNotificationScheduler {
  AdhkarNotificationScheduler({
    MethodChannel? channel,
    RoutineNotificationGateway? permissions,
  }) : _channel =
           channel ??
           const MethodChannel('com.example.mujahid/adhkar_reminders'),
       _permissions = permissions ?? RoutineNotificationScheduler.instance;

  static final instance = AdhkarNotificationScheduler();
  final MethodChannel _channel;
  final RoutineNotificationGateway _permissions;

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
    var allowed = await _permissions.areNotificationsEnabled();
    store.setNotificationsAllowed(allowed);
    if (active && !allowed && requestPermission) {
      allowed = await _permissions.requestPermission();
      if (allowed) allowed = await _permissions.areNotificationsEnabled();
      store.setNotificationsAllowed(allowed);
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
