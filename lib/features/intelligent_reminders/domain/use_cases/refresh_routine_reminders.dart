import 'package:flutter/foundation.dart';

import '../../../../core/notifications/routine_notification_scheduler.dart';
import '../../data/local/prayer_quiet_windows_provider.dart';
import '../entities/routine_pattern.dart';
import '../repositories/routine_event_repository.dart';
import 'get_routine_patterns.dart';

class RefreshRoutineReminders {
  RefreshRoutineReminders({
    RoutineEventRepository? repository,
    RoutineNotificationGateway? scheduler,
    PrayerQuietWindowsProvider? prayerWindowsProvider,
  }) : _patterns = GetRoutinePatterns(repository: repository),
       _scheduler = scheduler ?? RoutineNotificationScheduler.instance,
       _prayerWindowsProvider =
           prayerWindowsProvider ?? const PrayerQuietWindowsProvider();

  final GetRoutinePatterns _patterns;
  final RoutineNotificationGateway _scheduler;
  final PrayerQuietWindowsProvider _prayerWindowsProvider;

  Future<List<RoutinePattern>> call({required bool enabled}) async {
    if (!enabled) {
      debugPrint(
        '[RoutineReminders] routine feature disabled: cancelling routine ids only',
      );
      await _scheduler.cancelRoutineNotifications(includeTest: true);
      return const [];
    }

    final allowed = await _scheduler.areNotificationsEnabled();
    debugPrint(
      '[RoutineReminders] refresh requested: notificationsAllowed=$allowed',
    );
    if (!allowed) {
      debugPrint(
        '[RoutineReminders] notifications not allowed: refusing to schedule '
        'and cancelling routine ids only',
      );
      await _scheduler.cancelRoutineNotifications(includeTest: true);
      return const [];
    }

    final patterns = await _patterns();
    final prayerWindows = _prayerWindowsProvider();
    debugPrint(
      '[RoutineReminders] patterns ready: total=${patterns.length}, '
      'eligible=${patterns.where((pattern) => pattern.isEligible).length}, '
      'prayerWindows=${prayerWindows.length}',
    );
    await _scheduler.reschedule(
      patterns: patterns,
      prayerWindows: prayerWindows,
    );
    return patterns;
  }
}
