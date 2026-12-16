# Intelligent Reminders (RT) — Implementation Plan

## Summary

Build a local-first routine learning and reminder system that passively records meaningful worship completions, learns stable time-of-day patterns, and schedules gentle reminders only after enough evidence exists. The first integration targets Adhkar and Misbaha; Quran will use the same event contract later without changing the learner or scheduler.

## Context

- `lib/features/intelligent_reminders/` currently contains only folder notes.
- `/intelligent-reminders` is registered in `lib/app/router/app_router.dart`, but currently renders the generic feature shell.
- Adhkar has a meaningful completion callback in `adhkar_session_controller.dart` and local completion persistence in `adhkar_completion_store.dart`.
- Misbaha currently saves completed/counting sessions through `TasbihHistoryStore` in `good_deeds_page.dart`; individual taps are transient UI state.
- The app already uses local Drift (`AppDatabase`) and `SharedPreferences`; the routine event history should use Drift because it needs time-window queries, aggregation, retention, and future feature expansion.
- Prayer times are already calculated with `adhan` in the Fajr/prayer flow. Intelligent reminders should consume a small interface around that calculation rather than duplicate prayer logic.
- There is no complete local-notification integration in the feature yet. The Android manifest contains old `flutter_local_notifications` receiver entries, but the dependency is not currently declared in `pubspec.yaml`.

## System Impact

- Source of truth for learning becomes a local-only `routine_events` table, containing metadata only (activity type, activity key, completion time, duration/count where useful). No raw Quran text, dhikr text, or cloud upload is needed.
- Feature screens emit domain-level completion events through an injected recorder. The learner never reads widget state directly.
- A learner aggregates events into candidate routine slots. A candidate is not eligible for notification until it has enough evidence across multiple days and a stable time window.
- A daily planner selects at most three routine reminders per local calendar day. This cap applies only to RT reminders; prayer, system, and other feature notifications are outside this budget. Eligible activity types are balanced fairly rather than allowing one type to consume the whole budget.
- Notification scheduling is a side effect owned by a notification gateway. Replanning must cancel/replace only this feature's notification IDs and remain safe when permissions are denied.
- The system is opt-in at the feature level and must provide a disable/clear-data path; all routine data remains on-device.

## Recommended Approach

1. Add a domain event contract, for example `RoutineActivityType.adhkar`, `tasbih`, and future `quran`, plus `RoutineCompletionEvent`.
2. Add a Drift table and repository for append/read/purge operations. Record one event per meaningful completion:
   - Adhkar: session completion, with category key and completion time.
   - Misbaha: completed target or explicit save of a non-empty session, with a stable activity key; never record every tap.
   - Quran: integrate later at the reader's meaningful completion boundary.
3. Add a deterministic learner with an independent learning track per activity type (`quran`, `adhkar`, `tasbih`). Each track groups its own events by activity key and time-of-day buckets and becomes eligible only after at least 5 valid events across at least 3 distinct calendar days. One activity's evidence must never qualify another activity.
4. Add a reminder policy layer with:
   - maximum 3 RT notifications per local calendar day (separate from all non-RT notifications);
   - one reminder per activity slot per day;
   - no reminder before the minimum-learning threshold;
   - deduplication, deterministic priority, and fair distribution between eligible activity tracks;
   - a quiet-hours policy and prayer conflict policy that shifts a reminder to the next safe slot rather than firing during prayer;
   - no notification if the user already completed the activity in the relevant daily window.
5. Add a local notification gateway and scheduler. Use stable IDs, timezone-aware scheduling, permission handling, and a single reschedule operation after new learning data or settings changes.
6. Add a polished Arabic-first settings entry: a shared RT toggle row, where tapping the row opens an explanation/status page and tapping the switch only changes the toggle. The inner page uses the same persisted setting and shows learned tracks/evidence, quiet hours, notification permission state, and clear learned data. Keep the copy understandable and non-judgmental.
7. Add tests before wiring all UI: learner bucket/threshold tests, max-three planner tests, prayer-conflict shifting tests, timezone/day-boundary tests, repository tests, and integration tests for Adhkar/Misbaha event emission.

## Changes

- `lib/core/database/app_database.dart` and a new `lib/core/database/tables/routine_events_table.dart` — add the local event table and migration.
- `lib/features/intelligent_reminders/domain/entities/` — event, activity, learned-pattern, reminder-candidate, and policy entities.
- `lib/features/intelligent_reminders/domain/repositories/` — repository contracts for events, patterns, settings, and notification scheduling.
- `lib/features/intelligent_reminders/domain/use_cases/` — record completion, learn patterns, plan daily reminders, and clear data use cases.
- `lib/features/intelligent_reminders/data/local/` and `data/repositories/` — Drift implementation plus local settings storage.
- `lib/core/notifications/` — notification gateway and platform-independent scheduling interface; remove/reconcile stale manifest setup when the chosen package is added.
- `lib/core/...` prayer integration — expose a small prayer quiet-window provider backed by the existing `adhan` calculation.
- `lib/features/adhkar/presentation/state/adhkar_session_controller.dart` / session wiring — emit one event on session completion through an injected recorder.
- `lib/features/good_deeds/presentation/pages/good_deeds_page.dart` — emit one event at the agreed meaningful completion boundary, not per tap.
- `lib/features/intelligent_reminders/presentation/` and `lib/app/router/app_router.dart` — replace the shell route with the status/settings page.
- `test/features/intelligent_reminders/` and related feature tests — cover the full policy and integration behavior.

## Open Decisions Before Coding

1. Misbaha event boundary: a session is a learning event when a finite target is completed, or when an unfinished/non-target session is explicitly saved to history. The same session must carry an ID so completion + save cannot create two events.
2. Reminder activation: the user explicitly enables “يتعلم روتيني” from Settings. Learning may continue while disabled, but no RT notifications are scheduled.
3. Learning threshold: 5 valid events across 3 different days per activity track, independently for Quran, Adhkar, and Misbaha.
4. RT budget: at most 3 RT reminders per day, fairly distributed among eligible tracks; this does not include prayer or other app notifications.
5. Default quiet hours: 22:30–06:00, configurable and stored locally.
6. Prayer conflict: shift to 20–30 minutes after the prayer window, then skip if it would violate the RT budget or collide with another reminder.

## Verification

- Unit-test event retention, local-day grouping, circular time-of-day bucketing, confidence threshold, and duplicate suppression.
- Test that no plan contains more than three notifications and that all planned notifications avoid configured quiet/prayer windows.
- Test that insufficient evidence produces zero reminders.
- Test that Adhkar session completion records exactly one event and repeated rebuilds do not duplicate it.
- Test Misbaha completion/save behavior and deduplication.
- Test permission denied, disabled feature, cleared data, timezone/day rollover, and app restart.
- Run `dart format`, `flutter analyze`, and the targeted reminder/feature test suites.

## Implementation Status

- Completed: local routine event storage and completion hooks for Adhkar/Misbaha.
- Completed: Arabic Settings toggle, explanation page, and per-track learning status.
- Completed: independent learner with a 5-events/3-days threshold per activity type.
- Completed: daily RT planner with a three-reminder budget, quiet hours (22:30–06:00), and injectable prayer-window shifting.
- Completed: timezone-aware local notification scheduler for a seven-day rolling window using inexact delivery to avoid exact-alarm dependence.
- Completed: rescheduling on enable/disable and app startup when the feature is enabled.
- Verified: `flutter analyze` and 27 targeted tests pass.
- Pending environment verification: full Android APK build and on-device notification delivery. Prayer-window production data still needs to be exposed from the existing location/prayer calculation flow; the planner is ready to consume it and currently falls back without requesting location unexpectedly.
