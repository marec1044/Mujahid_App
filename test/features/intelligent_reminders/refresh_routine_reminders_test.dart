import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/core/notifications/routine_notification_scheduler.dart';
import 'package:mujahid/features/intelligent_reminders/data/local/prayer_quiet_windows_provider.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/prayer_quiet_window.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_completion_event.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_pattern.dart';
import 'package:mujahid/features/intelligent_reminders/domain/repositories/routine_event_repository.dart';
import 'package:mujahid/features/intelligent_reminders/domain/use_cases/refresh_routine_reminders.dart';

class _FakeRepository implements RoutineEventRepository {
  _FakeRepository(this.events);

  final List<RoutineCompletionEvent> events;

  @override
  Future<void> record(RoutineCompletionEvent event) async {}

  @override
  Future<List<RoutineCompletionEvent>> load({
    RoutineActivityType? activityType,
    DateTime? since,
  }) async => events;

  @override
  Future<void> purgeBefore(DateTime cutoff) async {}
}

class _FakeGateway implements RoutineNotificationGateway {
  _FakeGateway({required this.enabled});

  bool enabled;
  int cancelCalls = 0;
  List<RoutinePattern>? lastPatterns;
  List<PrayerQuietWindow>? lastPrayerWindows;

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<int> androidSdkInt() async => 31;

  @override
  Future<bool> requestPermission() async => enabled;

  @override
  Future<bool> openNotificationSettings() async => true;

  @override
  Future<void> showActivationTest() async {}

  @override
  Future<void> reschedule({
    required Iterable<RoutinePattern> patterns,
    Iterable<PrayerQuietWindow> prayerWindows = const [],
  }) async {
    lastPatterns = patterns.toList();
    lastPrayerWindows = prayerWindows.toList();
  }

  @override
  Future<void> cancelRoutineNotifications({bool includeTest = false}) async {
    cancelCalls++;
  }
}

List<RoutineCompletionEvent> _eligibleEvents() => [
  for (var day = 1; day <= 5; day++)
    RoutineCompletionEvent(
      id: 'adhkar-$day',
      activityType: RoutineActivityType.adhkar,
      activityKey: 'evening',
      occurredAt: DateTime(2026, 1, day, 21),
    ),
];

void main() {
  test('refuses to schedule when notifications are not allowed', () async {
    final gateway = _FakeGateway(enabled: false);
    final refresh = RefreshRoutineReminders(
      repository: _FakeRepository(_eligibleEvents()),
      scheduler: gateway,
      prayerWindowsProvider: const PrayerQuietWindowsProvider(days: 1),
    );

    final result = await refresh(enabled: true);

    expect(result, isEmpty);
    expect(gateway.cancelCalls, 1);
    expect(gateway.lastPatterns, isNull);
  });

  test('passes prayer windows when scheduling is allowed', () async {
    final gateway = _FakeGateway(enabled: true);
    final refresh = RefreshRoutineReminders(
      repository: _FakeRepository(_eligibleEvents()),
      scheduler: gateway,
      prayerWindowsProvider: const PrayerQuietWindowsProvider(days: 2),
    );

    final result = await refresh(enabled: true);

    expect(result.where((pattern) => pattern.isEligible), hasLength(1));
    expect(gateway.cancelCalls, 0);
    expect(gateway.lastPatterns, isNotNull);
    expect(gateway.lastPrayerWindows, hasLength(10));
  });

  test('disabled refresh cancels routine ids only', () async {
    final gateway = _FakeGateway(enabled: true);
    final refresh = RefreshRoutineReminders(
      repository: _FakeRepository(const []),
      scheduler: gateway,
      prayerWindowsProvider: const PrayerQuietWindowsProvider(days: 1),
    );

    final result = await refresh(enabled: false);

    expect(result, isEmpty);
    expect(gateway.cancelCalls, 1);
    expect(gateway.lastPatterns, isNull);
  });
}
