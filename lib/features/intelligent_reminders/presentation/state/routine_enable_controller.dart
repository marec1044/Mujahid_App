import 'package:flutter/foundation.dart';

import '../../../../core/notifications/routine_notification_scheduler.dart';
import '../../data/local/routine_settings_store.dart';
import '../../domain/use_cases/refresh_routine_reminders.dart';

enum RoutineEnableOutcome {
  enabled,
  awaitingSettings,
  denied,
  failed,
  ignored,
}

/// Orchestrates the routine notification permission flow.
///
/// The enabled flag is persisted only after native permission is verified.
/// Returning from system settings always re-checks
/// NotificationManagerCompat through [RoutineNotificationGateway].
class RoutineEnableController {
  RoutineEnableController({
    RoutineNotificationGateway? notifications,
    Future<void> Function(bool enabled)? setEnabled,
    Future<void> Function({required bool enabled})? refreshReminders,
  }) : _notifications =
           notifications ?? RoutineNotificationScheduler.instance,
       _setEnabled = setEnabled ?? RoutineSettingsStore.instance.setEnabled,
       _refreshReminders =
           refreshReminders ??
           (({required bool enabled}) =>
               RefreshRoutineReminders()(enabled: enabled));

  static const _logPrefix = '[RoutineReminders]';

  final RoutineNotificationGateway _notifications;
  final Future<void> Function(bool enabled) _setEnabled;
  final Future<void> Function({required bool enabled}) _refreshReminders;

  bool _waitingForSettings = false;
  bool _busy = false;
  bool _resumeCheckInProgress = false;

  bool get waitingForSettings => _waitingForSettings;
  bool get isBusy => _busy;

  Future<RoutineEnableOutcome> startEnable() async {
    if (_busy) {
      debugPrint('$_logPrefix enable flow ignored: already in progress');
      return RoutineEnableOutcome.ignored;
    }
    _busy = true;
    try {
      debugPrint('$_logPrefix permission request started');
      var allowed = await _checkPermission('initial');
      if (allowed) {
        return _activate();
      }

      final sdkInt = await _notifications.androidSdkInt();
      debugPrint('$_logPrefix android sdk for permission flow: $sdkInt');
      if (sdkInt >= 33) {
        debugPrint(
          '$_logPrefix requesting runtime POST_NOTIFICATIONS permission '
          '(Android 13+)',
        );
        final requested = await _notifications.requestPermission();
        debugPrint(
          '$_logPrefix runtime permission request completed: granted=$requested',
        );
        allowed = await _checkPermission('after runtime permission request');
        if (allowed) {
          return _activate();
        }
      } else {
        debugPrint(
          '$_logPrefix skipping runtime permission request on Android SDK '
          '$sdkInt; opening app notification settings directly',
        );
      }

      _waitingForSettings = true;
      debugPrint('$_logPrefix opening app notification settings');
      final opened = await _notifications.openNotificationSettings();
      debugPrint('$_logPrefix app notification settings opened: $opened');
      if (!opened) {
        _waitingForSettings = false;
        await _deactivate();
        return RoutineEnableOutcome.failed;
      }
      return RoutineEnableOutcome.awaitingSettings;
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix enable flow failed: $error\n$stackTrace',
      );
      _waitingForSettings = false;
      await _deactivate();
      return RoutineEnableOutcome.failed;
    } finally {
      _busy = false;
    }
  }

  Future<RoutineEnableOutcome> handleAppResumed() async {
    final waiting = _waitingForSettings;
    debugPrint(
      '$_logPrefix app resumed: waitingForNotificationPermission=$waiting',
    );
    if (!waiting || _resumeCheckInProgress) {
      return RoutineEnableOutcome.ignored;
    }
    _resumeCheckInProgress = true;
    _waitingForSettings = false;
    try {
      debugPrint('$_logPrefix permission checked after resume');
      final allowed = await _checkPermission('after resume');
      if (!allowed) {
        debugPrint(
          '$_logPrefix permission still denied after settings: '
          'turning routine reminders off',
        );
        await _deactivate();
        return RoutineEnableOutcome.denied;
      }
      return _activate();
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix resume permission check failed: $error\n$stackTrace',
      );
      await _deactivate();
      return RoutineEnableOutcome.failed;
    } finally {
      _resumeCheckInProgress = false;
    }
  }

  Future<void> disable() async {
    debugPrint('$_logPrefix disabling routine feature from toggle');
    _waitingForSettings = false;
    await _setEnabled(false);
    await _refreshReminders(enabled: false);
  }

  Future<bool> _checkPermission(String stage) async {
    final allowed = await _notifications.areNotificationsEnabled();
    debugPrint(
      '$_logPrefix current notification permission ($stage): enabled=$allowed',
    );
    return allowed;
  }

  Future<RoutineEnableOutcome> _activate() async {
    debugPrint(
      '$_logPrefix notification permission confirmed: enabling routine feature',
    );
    await _setEnabled(true);
    try {
      await _notifications.showActivationTest();
      debugPrint('$_logPrefix test notification shown');
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix test notification failed: $error\n$stackTrace',
      );
    }
    try {
      await _refreshReminders(enabled: true);
      debugPrint('$_logPrefix routine notifications scheduled');
    } catch (error, stackTrace) {
      debugPrint(
        '$_logPrefix routine reminder scheduling failed: $error\n$stackTrace',
      );
    }
    return RoutineEnableOutcome.enabled;
  }

  Future<void> _deactivate() async {
    await _setEnabled(false);
    await _refreshReminders(enabled: false);
    debugPrint('$_logPrefix routine reminders disabled and cancelled');
  }
}
