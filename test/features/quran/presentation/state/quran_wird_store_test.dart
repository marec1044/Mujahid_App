import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_activity_type.dart';
import 'package:mujahid/features/intelligent_reminders/domain/entities/routine_completion_event.dart';
import 'package:mujahid/features/intelligent_reminders/domain/repositories/routine_event_repository.dart';
import 'package:mujahid/features/intelligent_reminders/domain/use_cases/record_routine_completion.dart';
import 'package:mujahid/features/quran/presentation/state/quran_wird_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingRoutineRepository implements RoutineEventRepository {
  final List<RoutineCompletionEvent> events = [];

  @override
  Future<void> record(RoutineCompletionEvent event) async {
    events.add(event);
  }

  @override
  Future<List<RoutineCompletionEvent>> load({
    RoutineActivityType? activityType,
    DateTime? since,
  }) async => events;

  @override
  Future<void> purgeBefore(DateTime cutoff) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('day keys are zero-padded local calendar dates', () {
    expect(
      QuranWirdStore.dayKeyFor(DateTime(2026, 1, 5, 23, 59)),
      '2026-01-05',
    );
    expect(QuranWirdStore.dayKeyFor(DateTime(2026, 12, 19)), '2026-12-19');
  });

  test('load reads the stored completed days', () async {
    SharedPreferences.setMockInitialValues({
      QuranWirdStore.storageKey: ['2026-12-18', '2026-12-17'],
    });

    expect(await QuranWirdStore.load(), {'2026-12-18', '2026-12-17'});
  });

  test('toggle marks completion, persists it and records one event', () async {
    final repository = _RecordingRoutineRepository();
    final recorder = RecordRoutineCompletion(repository: repository);
    final completed = <String>{'2026-12-18'};
    final now = DateTime(2026, 12, 19, 8, 15);

    final result = await QuranWirdStore.toggle(
      completedDays: completed,
      now: now,
      khatmaDays: 30,
      hasStructuredPages: true,
      recorder: recorder,
    );

    expect(result, {'2026-12-18', '2026-12-19'});
    expect(completed, contains('2026-12-19'));
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList(QuranWirdStore.storageKey),
      unorderedEquals(['2026-12-18', '2026-12-19']),
    );
    expect(repository.events, hasLength(1));
    final event = repository.events.single;
    expect(event.id, 'quran-wird-2026-12-19');
    expect(event.activityType, RoutineActivityType.quran);
    expect(event.activityKey, 'khatma:30');
    expect(event.occurredAt, now);
    expect(event.count, 21); // ceil(604 / 30)
    expect(event.durationSeconds, isNull);
  });

  test('toggling a completed day removes it without recording again', () async {
    final repository = _RecordingRoutineRepository();
    final recorder = RecordRoutineCompletion(repository: repository);
    final completed = <String>{};
    final now = DateTime(2026, 12, 19, 8, 15);

    await QuranWirdStore.toggle(
      completedDays: completed,
      now: now,
      khatmaDays: 30,
      hasStructuredPages: true,
      recorder: recorder,
    );
    final cleared = await QuranWirdStore.toggle(
      completedDays: completed,
      now: now,
      khatmaDays: 30,
      hasStructuredPages: true,
      recorder: recorder,
    );

    expect(cleared, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(QuranWirdStore.storageKey), isEmpty);
    expect(repository.events, hasLength(1));
  });

  test('uses verse count when pages metadata is unavailable', () async {
    final repository = _RecordingRoutineRepository();
    final recorder = RecordRoutineCompletion(repository: repository);

    await QuranWirdStore.toggle(
      completedDays: <String>{},
      now: DateTime(2026, 12, 19),
      khatmaDays: 7,
      hasStructuredPages: false,
      recorder: recorder,
    );

    final event = repository.events.single;
    expect(event.activityKey, 'khatma:7');
    expect(event.count, 891); // ceil(6236 / 7)
  });
}
