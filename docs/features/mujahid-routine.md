# مجاهد يتعلم روتيني (Mujahid Routine)

Read-only technical audit of the routine feature in the Wird / Mujahid project. All statements below describe the current code on disk, not intended future behavior.

## 1. Feature overview

### What the feature is designed to do

"مجاهد يتعلم روتيني" is a local, privacy-oriented **routine learning and reminder** feature. It observes completed worship sessions from other features (adhan/adkhar sessions, tasbih sessions, and Quran wird completion), learns a habitual time slot per activity type, and schedules a small number of local notifications at those learned times.

The UI describes it as:

- learning the user's usual times "from completed sessions only",
- keeping learning on-device without sending habit history to a server,
- limiting routine notifications to three per day,
- respecting quiet hours (22:30–06:00) and prayer times.

### What is actually implemented

- **A global on/off setting** stored in `SharedPreferences` (`intelligent_reminders_enabled_v1`).
- **A settings entry and an info/toggle page** (`/settings/intelligent-reminders`).
- **Local completion event recording** in a Drift/SQLite table (`routine_events`) from three source features.
- **A deterministic local pattern learner** that produces one `RoutinePattern` per fixed activity type.
- **A local reminder planner** that produces up to three candidates per day, moving them outside quiet hours and prayer windows.
- **Local notification scheduling** for 7 days using `flutter_local_notifications`.
- **An Android notification permission/settings bridge** (`MethodChannel`).
- **A startup reconciliation** in `main.dart` that refreshes or disables the feature depending on notification permission.

### What is not implemented

- There is **no user-created or user-customized routine** (no create/edit/delete routine items, no custom times, no custom activities, no per-activity toggles).
- There is **no persistent routine model/table** and **no daily routine checklist**. Only completion events are persisted; patterns are recomputed in memory.
- There is **no routine-item completion checkbox** in the routine UI. Completion exists only in the source features; the routine feature infers patterns from those events.
- There is **no routine progress/streak/completion history UI** beyond sample counts and eligibility per activity type.
- There is **no backend/API integration** for routines; there is no Firestore code in `features/intelligent_reminders`, and `data/remote` contains only a placeholder `FOLDER_NOTE.txt`.
- Routine notifications have **no tap-to-navigate handling** (payloads are written but never consumed).

### How routines are presented

1. **Settings tile** — `IntelligentRemindersSettingsTile` appears inside the "مركز الإشعارات" section of `SettingsPage`. It shows the title `مجاهد يتعلم روتيني`, a subtitle that changes when enabled, a chevron, and an inline switch. Tapping the tile pushes `/settings/intelligent-reminders`; the switch runs the enable/disable flow directly.
2. **Info page** — `IntelligentRemindersInfoPage` shows:
   - header with back button and title `مجاهد يتعلم روتيني`,
   - hero card (`روتينك بإيدك` / `مجاهد يتعلم روتيني بهدوء`),
   - "كيف تعمل الميزة؟" explanation card,
   - **"حالة التعلّم"** card listing the three fixed tracks (الأذكار، المسبحة، القرآن) with either `اتعلمنا نمطًا واضحًا` or `N من 5 أحداث • M من 3 أيام`,
   - privacy and notification explanation cards,
   - the master `تفعيل مجاهد يتعلم روتيني` switch,
   - a button to open the device notification settings.
3. **Permission bottom sheet** — shown before enabling; explains the learning/notification promise and offers `اسمح بالإشعارات` / `ليس الآن`.
4. **Notifications** — an activation test notification (`مجاهد يتعلم روتينك`) and up to three scheduled reminders per day, with fixed copy per activity type.

### How routine activities are structured

Activities are not rows in a database. They are the fixed enum `RoutineActivityType`:

| Enum value | Serialized value (`name`) | Display label | `activityKey` written by recorders |
| --- | --- | --- | --- |
| `adhkar` | `adhkar` | الأذكار | Adhkar category id (e.g. `evening`) |
| `tasbih` | `tasbih` | المسبحة | Hardcoded `tasbih` |
| `quran` | `quran` | القرآن | `khatma:<khatmaDays>` (7, 15, or 30) |

Each recorded event is a `RoutineCompletionEvent` with `id`, `activityType`, `activityKey`, `occurredAt`, optional `durationSeconds`, and optional `count`.

### How users interact with routine items

- The only direct interaction is toggling the global feature on/off, dismissing/accepting the permission sheet, opening device notification settings, and viewing the learning status.
- There are no routine item cards to check off, edit, reorder, reschedule, or delete.
- The user interacts with "routine items" indirectly by completing adhkar sessions, tasbih sessions, or the daily Quran wird in their own features.

### Whether users can create or customize routines

No. Activity types are hardcoded; times are derived from event history; the only tunable values (quiet hours, max reminders, bucket size, minimum sample thresholds, prayer delay) are compile-time defaults in `PlanRoutineReminders`, `LearnRoutinePatterns`, and `PrayerQuietWindowsProvider`.

### Whether activities can be completed individually

Not in the routine feature. In the source features:

- **Adhkar**: completing an individual dhikr updates `AdhkarCompletionStore` only. A routine event is recorded only when the **entire category session** completes (`onSessionCompleted`).
- **Tasbih**: a routine event is recorded when a finite target completes or when the user saves the session to history (guarded once per started session).
- **Quran**: a routine event is recorded when the user manually marks/unmarks today's wird in the Khatma card; only the marking-complete transition records an event.

### How daily routines are represented

There is no daily routine entity and no per-day routine plan. What exists is:

- `RoutinePattern` per activity type: one strongest `activityKey`, one `anchorMinutes` (a 30-minute bucket), `sampleCount`, `distinctDays`, `confidence`, and `isEligible`.
- `RoutineReminderCandidate` generated for a specific occurrence date/time by `PlanRoutineReminders`.
- Notifications scheduled one-shot for up to 7 days ahead. There is no daily completion state, no weekday handling, and no multiple learned slots per activity type.

### How Quran activities are integrated

- `RoutineActivityType.quran` exists and is handled by the learner, planner, and notification copy (`وقت ورد القرآن` / `تحب تقرأ وردك المعتاد؟`).
- `RecordRoutineCompletion.quranSession()` writes a `quran` event.
- `QuranWirdStore.toggle()` in the Quran feature writes the event when the daily wird checkbox transitions from not-completed to completed, using `activityKey: 'khatma:<khatmaDays>'` and `count` equal to estimated daily reading units.
- The UI entry point is the **"ختمة وورد يومي"** card inside the Quran Tools section (`_khatmaCard` in `quran_page.dart`), not the reader or recitation flow.
- There is a separate `QuranDailyReminderService` (notification id `7401`, channel `quran_daily_wird`) that is **not** part of the routine feature.

## 2. Routine architecture

### Screens and UI components

| Component | Path | Role |
| --- | --- | --- |
| `IntelligentRemindersInfoPage` | `lib/features/intelligent_reminders/presentation/pages/intelligent_reminders_info_page.dart` | Main routine page: status, explanations, toggle, settings button, lifecycle permission resume handling. |
| `IntelligentRemindersSettingsTile` | `lib/features/intelligent_reminders/presentation/widgets/intelligent_reminders_settings_tile.dart` | Settings center tile with switch and navigation to the info page. |
| `showRoutineNotificationPermissionSheet` | `lib/features/intelligent_reminders/presentation/widgets/routine_notification_permission_sheet.dart` | Pre-enable consent/explanation bottom sheet. |
| `_LearningStatusCard`, `_TrackRow`, `_HeroCard`, `_InfoCard`, `_RoutineBackButton` | `intelligent_reminders_info_page.dart` | Private widgets for status and presentation. |
| Source UIs | `lib/features/adhkar/...`, `lib/features/good_deeds/presentation/pages/good_deeds_page.dart`, `lib/features/quran/presentation/pages/quran_page.dart` | Produce completion events indirectly. |

### Navigation and routes

- `/settings/intelligent-reminders` (`AppRoutes.intelligentRemindersInfo`, route name `intelligent-reminders-info`) builds `IntelligentRemindersInfoPage`. It is pushed from the settings tile with `context.push`.
- `/intelligent-reminders` (`AppRoutes.intelligentReminders`) is registered in `_featureRoutes` with `destination: null`, rendering a generic `FeaturePageShell`. **No production code navigates to this route**; it appears unused/legacy.
- The info page uses `FeaturePageShell(currentDestination: MujahidDestination.settings)` for the settings bottom navigation.

### State management

- `RoutineSettingsStore` — process-wide singleton `ChangeNotifier`; persists one boolean (`intelligent_reminders_enabled_v1`). Has `load()`, `setEnabled()`, `enabled`, `isLoaded`.
- `RoutineEnableController` — plain class (not a provider/cubit) instantiated separately by both the tile and the info page. Tracks `_busy`, `_waitingForSettings`, `_resumeCheckInProgress` locally and orchestrates permission → enable → refresh.
- Page/tile state — `StatefulWidget` with `AnimatedBuilder` on `RoutineSettingsStore`, `WidgetsBindingObserver` for app resume, `FutureBuilder<List<RoutinePattern>>` on the info page.
- Source-feature state — `AdhkarSessionStore`/`AdhkarSessionController`, `CustomTasbihController`, and `QuranPage` state call `RecordRoutineCompletion`.

### Controllers

- `RoutineEnableController` (`presentation/state/routine_enable_controller.dart`):
  - `startEnable()`: checks permission; on Android SDK >= 33 requests runtime permission; otherwise opens notification settings; returns `enabled`, `awaitingSettings`, `denied`, `failed`, or `ignored`.
  - `handleAppResumed()`: re-checks permission when returning from settings.
  - `disable()`: sets enabled false and cancels routine notifications.
  - `_activate()`: sets enabled true, shows activation test, refreshes reminders.
  - `_deactivate()`: sets enabled false and cancels reminders.
- No separate controller exists for learning status; the info page directly invokes `GetRoutinePatterns()`.

### Business logic / use cases

| Use case | Responsibility |
| --- | --- |
| `RecordRoutineCompletion` | Creates `RoutineCompletionEvent` objects for adhkar/tasbih/quran and writes via `RoutineEventRepository`. |
| `GetRoutinePatterns` | Loads all events from the repository and runs `LearnRoutinePatterns`. |
| `LearnRoutinePatterns` | Groups events by type, selects the activity key with most events, buckets times into 30-minute slots, picks the strongest bucket, computes `distinctDays`, `confidence`, and eligibility (`>=5` events and `>=3` distinct days). |
| `PlanRoutineReminders` | Takes eligible patterns, up to `maxPerDay` (3), sorted by enum index; computes next occurrence of `anchorMinutes`; moves outside quiet hours and prayer windows; returns sorted candidates. |
| `RefreshRoutineReminders` | If disabled: cancels routine notifications. If notifications not allowed: cancels and returns. Otherwise loads patterns and prayer windows and calls scheduler `reschedule`. |

### Routine models / entities

All in `lib/features/intelligent_reminders/domain/entities/`:

- `RoutineActivityType` — enum `adhkar`, `tasbih`, `quran`; `value` = `name`; `fromValue()` returns null for unknown strings.
- `RoutineCompletionEvent` — immutable event (`id`, `activityType`, `activityKey`, `occurredAt`, `durationSeconds?`, `count?`).
- `RoutinePattern` — learned pattern per type (`activityType`, `activityKey`, `anchorMinutes`, `sampleCount`, `distinctDays`, `confidence`, `isEligible`).
- `RoutineReminderCandidate` — planned occurrence (`activityType`, `activityKey`, `scheduledAt`, `anchorMinutes`).
- `PrayerQuietWindow` — `start`, `end`, `contains(DateTime)`.

There is no `Routine`, `RoutineItem`, `DailyRoutine`, or routine-completion entity.

### Activity models and types

- Routine activity identity is only `RoutineActivityType` plus a free-form `activityKey` string. No `Activity` table/entity exists.
- Challenge has its own separate `ChallengeTask` enum (`prayer`, `quran`, `azkar`, `goodDeed`, `personalJihad`) and `TaskRecord`; it is not shared with routines.
- Adhkar has `AdhkarCategory`/`Dhikr`; Quran has its own catalog/verse models. None are reused as routine models.

### Services and repositories

- `RoutineEventRepository` (domain interface): `record`, `load({activityType, since})`, `purgeBefore`.
- `DriftRoutineEventRepository` (data): implements it against `AppDatabase.instance`.
- `RoutineNotificationGateway` (interface in core notifications): permission checks, settings, activation test, reschedule, cancel.
- `RoutineNotificationScheduler` (singleton): `flutter_local_notifications` implementation plus Android `MethodChannel` `com.example.mujahid/routine_notifications`.
- `PrayerQuietWindowsProvider`: uses the `adhan` package with hardcoded Alexandria coordinates and Egyptian calculation method to build 7 days × 5 prayer windows of 20 minutes each.
- `RoutineSettingsStore`: `SharedPreferences`-backed singleton.
- No remote service, API client, or Firestore repository exists for routines.

### Local Drift database

- `AppDatabase` (`lib/core/database/app_database.dart`) includes `RoutineEvents` in `@DriftDatabase(tables: [...])`.
- Production database file: `<app documents>/mujahid.sqlite`, opened lazily via `NativeDatabase.createInBackground`.
- `schemaVersion` is `4`; `onUpgrade` creates `routine_events` when upgrading from `< 4`; fresh installs create it via `createAll()`.
- Generated table/entity code is in `lib/core/database/app_database.g.dart`.

### Backend/API integrations

None for routines. The routine feature is local-only:

- events in Drift/SQLite,
- enabled flag in `SharedPreferences`,
- notifications locally scheduled on-device.
There is no Firestore path, cloud function, or sync mechanism for routine events/patterns/settings.

## 3. Activity lifecycle

### Defined

- Types are the fixed enum `RoutineActivityType` (`adhkar`, `tasbih`, `quran`).
- Activity keys are supplied by the caller:
  - adhkar: category id,
  - tasbih: literal `tasbih`,
  - quran: `khatma:<khatmaDays>`.
- Event ids:
  - adhkar: `adhkar:<categoryId>:<session.startedAt.microsecondsSinceEpoch>`,
  - tasbih: `tasbih:<DateTime.now().microsecondsSinceEpoch>` from `CustomTasbihController.start`,
  - quran: `quran-wird-<yyyy-MM-dd>`.

### Loaded

- `GetRoutinePatterns.call()` calls `repository.load()` with no filters, so all rows are loaded ordered by `occurredAt DESC`.
- The repository ignores rows whose `activityType` does not match a known enum value.
- Learning happens entirely in memory; no learned pattern is stored.

### Displayed

- Only the info page displays learning status.
- For each of the three types it shows either `اتعلمنا نمطًا واضحًا` or `sampleCount من 5 أحداث • distinctDays من 3 أيام`.
- The displayed counts come from the learner's chosen **strongest `activityKey` only** (not all events for that type).
- Learned anchor time, activity key, confidence, and next scheduled notification are not shown.
- Incorrect/missing counts display as zero via a locally constructed empty `RoutinePattern` (duplicated empty-pattern factory in the page).

### Selected or configured

- There is no selection or per-activity configuration.
- The only configuration is the global enable/disable toggle.
- Behavior constants (quiet hours 22:30–06:00, max 3/day, 30-minute buckets, 5 events / 3 days thresholds, 25-minute prayer delay, 7-day schedule horizon) are hardcoded defaults.

### Marked as completed

There is no routine-level completion action. Completion is recorded from source features:

1. **Adhkar** (`AdhkarSessionStore._createController`):
   - `onSessionCompleted` fires when all dhikrs in the category reach target in `AdhkarSessionController.tap()`.
   - Calls `_routineRecorder.adhkarSession(sessionId, categoryId, occurredAt: DateTime.now(), durationSeconds: session.elapsed.inSeconds)`.
   - Individual dhikr completion only calls `AdhkarCompletionStore.markCompleted(dhikr.id)` and is not sent to the routine recorder.
   - The call is fire-and-forget (returned `Future` is not awaited and errors are not handled).
2. **Tasbih** (`GoodDeedsPage`):
   - `_recordRoutineEvent()` calls `tasbihSession(sessionId: _controller.sessionId, occurredAt: DateTime.now(), count: _controller.count)`.
   - Called when `CustomTasbihTapResult.completed` occurs (finite target reached) and from `_saveToHistory()`.
   - Guarded by `_routineEventRecorded` so only the first event per started session is recorded. `_start()` resets the guard; `resetCount()`/rebuild after completion does not.
   - Saving before completion records a partial-count event and sets the guard, so reaching the target later does not record a completion event.
   - Unlimited target (`0`) never returns `completed`; it only records if the user saves to history.
   - The returned `Future` is not awaited.
3. **Quran** (`QuranWirdStore.toggle` called by `QuranPage._toggleWirdComplete`):
   - Toggles the day key in `_completedWirdDays` and persists it to `SharedPreferences` under `quran.reader.completedWirdDays`.
   - Only when transitioning from not-completed to completed calls `quranSession(sessionId: 'quran-wird-$todayKey', activityKey: 'khatma:$khatmaDays', occurredAt: now, count: ceil(totalUnits/khatmaDays))`.
   - `totalUnits` is 604 when catalog has structured pages, otherwise 6236 verses.
   - `durationSeconds` is null; nothing measures reading time or actual verses read.
   - Unmarking removes the day from `SharedPreferences` but does **not** delete or retract the routine event in Drift. Re-marking the same day upserts the same id with a new timestamp.

Note: all three recorders write events regardless of whether `RoutineSettingsStore.enabled` is true. Events accumulate even while the feature is off or before first enable.

### Tracked over time

- Persistence is the `routine_events` table. Every event row stores a timestamp; history is not aggregated or rolled up.
- Learning uses event timestamps (`hour * 60 + minute`) bucketed into 30-minute windows, picks the most frequent bucket and most frequent key per type, and requires 5 events across 3 local calendar days for the strongest key.
- There is no daily completion record, no streak, no "completed today" state, and no persistence of learned patterns.
- `RoutineEventRepository.purgeBefore(cutoff)` exists but is never called anywhere in `lib/`, so events are never pruned.

### Reset or repeated

- No routine-specific reset or clear-history action exists in UI or use cases.
- Turning the feature off cancels scheduled routine notifications (including the activation test) but preserves all events and learning status.
- Source resets:
  - Adhkar starts a fresh session with a new timestamp-based session id, producing a new event id if completed again.
  - Tasbih `start()` creates a new session id and resets the recording guard; `resetCount()` does not.
  - Quran uses a per-day id, so multiple completions on the same day overwrite one row rather than adding rows.
- Repeating/changing the Quran khatma length clears `quran.reader.completedWirdDays` and changes the `activityKey` (`khatma:7/15/30`), splitting learned history by key.

### Quran activity completion tracking conclusion

The Quran activity type has **real user-triggered completion persistence** for the daily wird checkbox (in `SharedPreferences` plus a routine event), but it is **not** connected to actual reading, page navigation, or recitation. It is a manual "I completed today's wird" toggle in the Quran Tools section, and it is recorded as a routine event on completion only.

## 4. Database architecture

### Table: `routine_events`

Defined in `lib/core/database/tables/routine_events_table.dart`; generated as `RoutineEvents` / `RoutineEvent` / `RoutineEventsCompanion`.

| Column | SQLite/Drift type | Constraints | Notes |
| --- | --- | --- | --- |
| `id` | `TEXT` (`TextColumn`) | Primary key | Caller-supplied string; `insertOnConflictUpdate` upserts on this key. |
| `activityType` | `TEXT` (`TextColumn`, named `activityType`) | Not null | Stores `RoutineActivityType.value` (`adhkar`/`tasbih`/`quran`). |
| `activityKey` | `TEXT` (`TextColumn`, named `activityKey`) | Not null | Category id, `tasbih`, or `khatma:<days>`. |
| `occurredAt` | `DATETIME` (`DateTimeColumn`, named `occurredAt`) | Not null | Event timestamp, used for ordering and learning. |
| `durationSeconds` | `INTEGER` (`IntColumn`, named `durationSeconds`) | Nullable | Only populated for adhkar sessions. |
| `count` | `INTEGER` (`IntColumn`) | Nullable | Populated for tasbih and quran events. |

There are no foreign keys, no indexes beyond the primary key, no uniqueness constraint on `(activityType, activityKey, occurredAt)`, and no routine/activity metadata table. The table stores metadata only, not worship text or content.

### Relationships

- No relations to other tables. `routine_events` is standalone.
- Logical (not enforced) relationships:
  - `activityType = adhkar` + `activityKey = Adhkar.id` (category id from `adhkar` table/catalog).
  - `activityType = quran` + `activityKey = khatma:<days>` (references Quran reader preference key, not a table FK).
  - `activityType = tasbih` + fixed key `tasbih`.
- No link to Firebase Auth uid, Journey, Challenge, or any remote document.

### Queries

All queries are in `DriftRoutineEventRepository`:

1. **Insert/upsert** (`record`):
   ```sql
   INSERT INTO routine_events (id, activityType, activityKey, occurredAt, durationSeconds, count)
   VALUES (...)
   ON CONFLICT(id) DO UPDATE ...
   ```
   Implemented via `into(database.routineEvents).insertOnConflictUpdate(RoutineEventsCompanion.insert(...))`.
2. **Load** (`load`):
   - `SELECT * FROM routine_events ORDER BY occurredAt DESC`
   - Optional `WHERE activityType = ?` if `activityType` provided.
   - Optional `WHERE occurredAt >= ?` if `since` provided.
   - Maps rows to `RoutineCompletionEvent`, skipping rows with unknown `activityType` strings.
   - Production callers (`GetRoutinePatterns`) always call `load()` without filters.
3. **Purge** (`purgeBefore`):
   - `DELETE FROM routine_events WHERE occurredAt < ?`
   - Implemented but unused in production.

### How routines are stored

No routine definition/plan is stored. Only:
- global enabled flag in `SharedPreferences` (`intelligent_reminders_enabled_v1`),
- completion events in `routine_events`,
- scheduling state implicitly in the OS notification manager (Derived, not stored in the app DB).

### How activities are represented

As rows with `activityType` + `activityKey` strings; the fixed type set comes from the Dart enum, not a table. No user-defined activities can be stored.

### Whether activity completion is persisted

Yes, but only as **source-generated completion events** in `routine_events` (plus separate source-specific stores such as `AdhkarCompletionStore`, `QuranWirdStore`, and tasbih history). There is no persisted record of a routine being "completed for a day", and no completion UI in the routine feature.

### How progress is calculated

Progress is not calculated/persisted as a percentage. The learner computes per-type evidence at read time:

- group events by `activityType`,
- choose the `activityKey` with the most events,
- bucket those events by 30 minutes of day,
- choose the bucket with the most events,
- `sampleCount` = number of events for strongest key,
- `distinctDays` = distinct local dates among strongest key's events,
- `confidence` = strongest bucket count / strongest key count,
- `isEligible` = `sampleCount >= 5 && distinctDays >= 3`.

The UI displays only `sampleCount` / 5 and `distinctDays` / 3.

### Whether routines share completion infrastructure with other features

No shared completion store/table. Each feature has its own persistence:

- Adhkar completion: `AdhkarCompletionStore` in `SharedPreferences` (`adhkar_completed_at_v1`, 24-hour retention).
- Adhkar session counts: in-memory `AdhkarSessionController`; only a completed full session emits a routine event.
- Tasbih history: `TasbihHistoryStore` (`good_deeds_tasbih_history_v1`) in `SharedPreferences`; `CustomTasbihController` is in-memory.
- Quran wird days: `QuranWirdStore` in `SharedPreferences` (`quran.reader.completedWirdDays`); last-read position in `QuranProgressStore`.
- Prayer: `PrayerTracker` in `SharedPreferences`; Journey/Challenge: Firestore.
- Routine events: Drift `routine_events` only.

The only "sharing" is that source features call `RecordRoutineCompletion` to write into the routine table, and the adhkar notification scheduler reuses `RoutineNotificationScheduler.areNotificationsEnabled()` as a permission check.

### How migrations affect routine data

- `AppDatabase.schemaVersion` is `4`.
- Fresh installs create all tables including `routine_events` in `onCreate`.
- Upgrades from `< 4` run `m.createTable(routineEvents)` in `onUpgrade`. This is additive only; existing tables/data are untouched.
- There is no data migration, backfill, column alteration, or deletion of routine events.
- The migration test in `test/core/database/app_database_migration_test.dart` only covers `v2 → v3` Quran tables; there is **no test for `v3 → v4`** creating `routine_events`.
- `lib/core/database/README.md` is stale: it states `schemaVersion is currently 1` and describes adding tables to `app_database.dart`, while the actual code is at version 4 and has table files.
- `PurgeBefore` being unused means routine event data also grows unbounded across app updates; no migration prunes it.

### Missing persistence / completion tracking (explicit)

- Missing: persisted `Routine` definitions, routine items, user-selected schedule/time overrides, per-day routine completion/check-offs, pattern history/snapshots, and a routine progress/streak store.
- Missing: deletion/retraction of routine events when a source completion is undone (notably Quran wird unmark).
- Missing: automatic persistence of "notification sent/opened/acted on" state.
- Missing: retention/purge policy usage (`purgeBefore` is dead code).
- Present but partial: source completion events are persisted; they are metadata only and are not linked to a user account.

## 5. Complete file map

| File Path | Responsibility | Feature Role |
| --- | --- | --- |
| `lib/features/intelligent_reminders/domain/entities/routine_activity_type.dart` | Fixed enum (`adhkar`, `tasbih`, `quran`) with string conversion helpers | Core activity type model |
| `lib/features/intelligent_reminders/domain/entities/routine_completion_event.dart` | Event entity (`id`, type, key, time, duration, count) | Completion model |
| `lib/features/intelligent_reminders/domain/entities/routine_pattern.dart` | Learned pattern entity per activity type | Learning result model |
| `lib/features/intelligent_reminders/domain/entities/routine_reminder_candidate.dart` | Planned reminder entity | Planning result model |
| `lib/features/intelligent_reminders/domain/entities/prayer_quiet_window.dart` | Prayer time window entity with `contains()` | Prayer avoidance model |
| `lib/features/intelligent_reminders/domain/repositories/routine_event_repository.dart` | Abstract repository contract (`record`, `load`, `purgeBefore`) | Domain boundary |
| `lib/features/intelligent_reminders/domain/use_cases/record_routine_completion.dart` | Creates and records `adhkarSession`, `tasbihSession`, `quranSession` events | Event ingestion use case |
| `lib/features/intelligent_reminders/domain/use_cases/learn_routine_patterns.dart` | Deterministic bucketing/threshold learner | Pattern learning logic |
| `lib/features/intelligent_reminders/domain/use_cases/get_routine_patterns.dart` | Loads all events and runs learner | Pattern query use case |
| `lib/features/intelligent_reminders/domain/use_cases/plan_routine_reminders.dart` | Plans up to 3 daily candidates; quiet hours + prayer delay | Reminder scheduling logic |
| `lib/features/intelligent_reminders/domain/use_cases/refresh_routine_reminders.dart` | Checks master flag/permission; loads patterns/windows; reschedules or cancels | Rebuild reminders use case |
| `lib/features/intelligent_reminders/data/repositories/drift_routine_event_repository.dart` | Drift implementation of event repository | Local persistence adapter |
| `lib/features/intelligent_reminders/data/local/routine_settings_store.dart` | SharedPreferences-backed `enabled` flag singleton | Feature state |
| `lib/features/intelligent_reminders/data/local/prayer_quiet_windows_provider.dart` | Generates 7 days of prayer windows via `adhan` (Alexandria/Egyptian) | Prayer avoidance input |
| `lib/features/intelligent_reminders/presentation/state/routine_enable_controller.dart` | Permission/enable/resume/disable orchestration | UI flow controller |
| `lib/features/intelligent_reminders/presentation/pages/intelligent_reminders_info_page.dart` | Routine info page, learning status, toggle, device settings button | Primary UI screen |
| `lib/features/intelligent_reminders/presentation/widgets/intelligent_reminders_settings_tile.dart` | Settings center tile with switch and navigation | Settings entry UI |
| `lib/features/intelligent_reminders/presentation/widgets/routine_notification_permission_sheet.dart` | Permission/consent bottom sheet | Pre-enable UI |
| `lib/core/database/tables/routine_events_table.dart` | Drift table definition for `routine_events` | Local DB schema |
| `lib/core/database/app_database.dart` | Drift database, table registration, `schemaVersion = 4`, migration | Local DB host |
| `lib/core/database/app_database.g.dart` | Generated Drift table/data classes (`$RoutineEventsTable`, `RoutineEvent`, `RoutineEventsCompanion`) | Generated persistence code |
| `lib/core/database/README.md` | Database documentation (stale schema version note) | Documentation |
| `lib/core/notifications/routine_notification_scheduler.dart` | `RoutineNotificationGateway` + `flutter_local_notifications` scheduler + Android MethodChannel bridge | Notification platform boundary |
| `lib/core/notifications/adhkar_notification_scheduler.dart` | Android adhkar scheduler; calls `RoutineNotificationScheduler.areNotificationsEnabled()` for permission check | Shared permission dependency |
| `lib/core/notifications/FOLDER_NOTE.txt` | Placeholder note | Placeholder |
| `lib/main.dart` | Loads routine settings at startup; refreshes or disables based on permission | App bootstrap integration |
| `lib/app/router/app_routes.dart` | Route constants `/intelligent-reminders`, `/settings/intelligent-reminders` | Navigation constants |
| `lib/app/router/app_router.dart` | Registers both routine routes; info page route is real, generic route unused | Navigation wiring |
| `lib/features/settings/presentation/pages/settings_page.dart` | Notification center hosting `IntelligentRemindersSettingsTile` | Settings integration |
| `android/app/src/main/kotlin/com/example/mujahid/MainActivity.kt` | Handles `com.example.mujahid/routine_notifications` channel: `areNotificationsEnabled`, `getAndroidSdkInt`, `openAppNotificationSettings` | Android permission/settings bridge |
| `android/app/src/main/AndroidManifest.xml` | `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, boot receivers, flutter_local_notifications receivers | Android platform config |
| `lib/features/adhkar/presentation/state/adhkar_session_store.dart` | Creates `RecordRoutineCompletion`; records adhkar session on full category completion | Adhkar event producer |
| `lib/features/adhkar/presentation/state/adhkar_session_controller.dart` | Calls `onSessionCompleted` once all dhikrs complete | Adhkar completion trigger |
| `lib/features/adhkar/presentation/state/adhkar_completion_store.dart` | Separate 24-hour per-dhikr completion persistence (not routine) | Adhkar completion storage |
| `lib/features/good_deeds/presentation/pages/good_deeds_page.dart` | Calls `tasbihSession` on target completion or save-to-history | Tasbih event producer |
| `lib/features/good_deeds/presentation/state/custom_tasbih_controller.dart` | In-memory tasbih session/count/sessionId/startedAt | Tasbih source state |
| `lib/features/good_deeds/presentation/state/tasbih_history_store.dart` | Separate tasbih history in SharedPreferences (not routine) | Tasbih history storage |
| `lib/features/quran/presentation/state/quran_wird_store.dart` | Persists daily Quran wird completion and records `quranSession` on completion transition | Quran event producer |
| `lib/features/quran/presentation/pages/quran_page.dart` | Khatma/wird card, `_toggleWirdComplete`, `_setKhatmaDays`, `RecordRoutineCompletion` injection | Quran event UI |
| `lib/features/quran/data/services/quran_daily_reminder_service.dart` | Separate daily Quran notification service (not routine) | Related reminder feature |
| `lib/features/prayer/data/prayer_commitment_sync.dart` | Mirrors prayer log into Journey/Challenge Firestore (not routed into routine) | Cross-feature comparison |
| `test/features/intelligent_reminders/learn_routine_patterns_test.dart` | Tests learner thresholds, keys, buckets, confidence | Unit tests |
| `test/features/intelligent_reminders/plan_routine_reminders_test.dart` | Tests 3/day budget, quiet hour/prayer delay | Unit tests |
| `test/features/intelligent_reminders/prayer_quiet_windows_provider_test.dart` | Tests 5 windows/day ordering and prayer-window delay | Unit tests |
| `test/features/intelligent_reminders/refresh_routine_reminders_test.dart` | Tests permission denial, scheduling pass-through, disabled cancellation | Unit tests |
| `test/features/intelligent_reminders/routine_enable_controller_test.dart` | Tests Android SDK <33/>=33 permission flows, settings failure, resume | Unit tests |
| `test/features/quran/presentation/state/quran_wird_store_test.dart` | Tests day keys, persistence, event recording/dedup, verse-count fallback | Integration tests for Quran producer |
| `test/core/notifications/adhkar_notification_scheduler_test.dart` | Mocks the routine notification channel for adhkar permission checks | Shared-channel test |

Placeholder files under `lib/features/intelligent_reminders/**/FOLDER_NOTE.txt` state that folders are reserved for future implementation; there are no real files in `data/models` or `data/remote`.

## 6. End-to-end data flow

### A. Recording completion (source feature → SQLite)

```
AdhkarSessionController.tap()
  └─ all dhikrs in category complete
      └─ AdhkarSessionStore.onSessionCompleted
          └─ RecordRoutineCompletion.adhkarSession(...)   [future not awaited]
              └─ DriftRoutineEventRepository.record(event)
                  └─ routine_events INSERT/UPDATE (PK = event.id)

GoodDeedsPage (_handleTap completed OR _saveToHistory)
  └─ _recordRoutineEvent() [once per started session]
      └─ RecordRoutineCompletion.tasbihSession(...)       [future not awaited]
          └─ DriftRoutineEventRepository.record(event)
              └─ routine_events INSERT/UPDATE (PK = sessionId)

QuranPage._toggleWirdComplete()
  └─ QuranWirdStore.toggle(...)
      ├─ mutate _completedWirdDays + write SharedPreferences (quran.reader.completedWirdDays)
      └─ if just completed:
          └─ RecordRoutineCompletion.quranSession(...)    [awaited]
              └─ DriftRoutineEventRepository.record(event)
                  └─ routine_events INSERT/UPDATE (PK = quran-wird-YYYY-MM-DD)
```

No step in this path invokes `RefreshRoutineReminders()` or updates scheduled notifications.

### B. Learning status display

```
User opens /settings/intelligent-reminders
  └─ IntelligentRemindersInfoPage.initState()
      ├─ RoutineSettingsStore.load() (SharedPreferences)
      └─ GetRoutinePatterns()()
          └─ DriftRoutineEventRepository.load()
              └─ SELECT * FROM routine_events ORDER BY occurredAt DESC
          └─ LearnRoutinePatterns(events)
              └─ 3 RoutinePattern objects (one per enum value; in memory)
          └─ FutureBuilder → _LearningStatusCard(_TrackRow per type)
```

Toggling the switch calls `RoutineEnableController`, which updates `RoutineSettingsStore` and calls `RefreshRoutineReminders`. The info page reloads patterns after enable/disable/resume outcomes.

### C. Enabling and scheduling

```
User taps switch on Settings tile or Info page
  └─ showRoutineNotificationPermissionSheet() → bool accepted
      └─ if accepted: RoutineEnableController.startEnable()
          ├─ areNotificationsEnabled() (Android MethodChannel / iOS plugin)
          ├─ if not allowed:
          │    ├─ androidSdkInt() (Android MethodChannel; 0 on other platforms)
          │    ├─ if sdk >= 33: requestPermission() (flutter_local_notifications)
          │    └─ if still not allowed: openNotificationSettings()
          └─ if allowed: _activate()
              ├─ RoutineSettingsStore.setEnabled(true) → SharedPreferences
              ├─ RoutineNotificationScheduler.showActivationTest() [failure logged/ignored]
              └─ RefreshRoutineReminders()(enabled: true) [failure logged/ignored]
                  ├─ areNotificationsEnabled() check
                  ├─ GetRoutinePatterns() → load + learn
                  ├─ PrayerQuietWindowsProvider() → 7 days × 5 windows
                  └─ RoutineNotificationScheduler.reschedule(patterns, windows)
                      ├─ initialize() timezone + flutter_local_notifications
                      ├─ cancel owned ids 41000..41062
                      ├─ PlanRoutineReminders(maxPerDay: 3) for day 0..6
                      └─ zonedSchedule(id, title, body, scheduledDate, payload: type)
```

Returning from device settings triggers `didChangeAppLifecycleState(resumed)` → `handleAppResumed()` if waiting; this re-checks permission and activates or deactivates.

### D. Disabling / startup reconciliation

```
Toggle off (tile or info page)
  └─ RoutineEnableController.disable()
      ├─ RoutineSettingsStore.setEnabled(false)
      └─ RefreshRoutineReminders(enabled: false)
          └─ RoutineNotificationScheduler.cancelRoutineNotifications(includeTest: true)
              └─ cancel ids 41000..41062 + 41090

App startup (main._initializeApp)
  └─ RoutineSettingsStore.load()
  └─ if enabled:
      ├─ areNotificationsEnabled()
      ├─ if allowed: unawaited RefreshRoutineReminders()(enabled: true)
      └─ else: setEnabled(false) + unawaited RefreshRoutineReminders()(enabled: false)
```

### E. User interaction with notifications

Routine notifications are scheduled with `payload: candidate.activityType.value` (and the test payload `routine_activation_test`), but:

- `RoutineNotificationScheduler.initialize()` registers no `onDidReceiveNotificationResponse` callback.
- No code reads `getNotificationAppLaunchDetails()` or the routine payload.
- Android `MainActivity.onNewIntent()` only routes adhkar/prayer extras and music actions, not routine payloads.

Tapping a routine notification therefore has no routine-specific navigation/action handling.

## 7. Cross-feature relationships

### جاهد نفسك (Journey)

- Implemented in `features/journey` with `Journey` (single battle type, status, start date) and daily binary `DayAnswer` records, stored in Firestore under the signed-in user (`users/{uid}/journeys`, etc. via `JourneyFirestorePaths`).
- No code in `features/journey` imports routine files or reads `routine_events`.
- Routine code does not import Journey.
- Indirect cross-feature bridge: `PrayerCommitmentSync.sync()` mirrors the daily prayer log into an active Journey (`answerToday`) and into the active Challenge (`ChallengeTask.prayer`). Routine events are not part of that bridge.
- Consequence: routine completion of adhkar/tasbih/Quran does not affect Journey answers, and Journey activity does not feed the routine learner.

### تحدي 30 يوم (Challenge)

- Implemented in `features/challenge` with Firestore-backed `Challenge` and `TaskRecord` for five tasks: `prayer`, `quran`, `azkar`, `goodDeed`, `personalJihad`.
- Task completion is manual via `setTask` (current day only, editable while day 1..30); `ChallengeTaskSource.prayerLog` exists for the prayer sync, but there is no automatic sync from routine/adkhar/Quran/tasbih features.
- No imports between `challenge` and `intelligent_reminders`.
- Although task names overlap (`azkar`, `quran`), the models, storage, and completion criteria are completely separate; routine events and patterns do not update Challenge, and Challenge task records do not update routine patterns.

### المصحف (Quran)

- `QuranPage` (the Mushaf/reader) contains the Khatma card in its Tools section.
- `QuranWirdStore.toggle()` records `quran` routine events on daily wird completion; it uses `SharedPreferences` key `quran.reader.completedWirdDays` and sends `activityKey: 'khatma:<days>'`.
- `QuranPage._setKhatmaDays()` changes khatma length and clears completed wird days, but does not clear routine events.
- Reading pages, bookmarks, favorites, memorization, tafsir, and recitation do not emit routine events.
- Separate Quran reminder: `QuranDailyReminderService` uses notification id `7401` and channel `quran_daily_wird`; it is independent of routine notifications and does not use the routine scheduler.
- Shared tip: routine scheduler's notification IDs/channels are isolated from Quran (and prayer/adhkar) notifications.

### Shared progress/completion infrastructure

- No shared routine/check-off progress bus or table. Each feature persists separately:
  - Adhkar: `AdhkarCompletionStore` (24h check marks in prefs) + in-memory session counters.
  - Tasbih: in-memory `CustomTasbihController` + `TasbihHistoryStore` (prefs).
  - Quran: `QuranProgressStore` (last page/surah prefs) + `QuranWirdStore` (daily completed days prefs).
  - Prayer: `PrayerTracker` (prefs) + `PrayerCommitmentSync` (Firestore mirroring to Journey/Challenge).
  - Journey/Challenge: Firestore.
  - Routine: Drift `routine_events` + in-memory learning.
- The adhkar notification scheduler (`AdhkarNotificationScheduler`) calls `RoutineNotificationScheduler.instance.areNotificationsEnabled()` for the shared Android notification permission check, but uses its own native MethodChannel (`com.example.mujahid/adhkar_reminders`) and own alarms. It never cancels routine IDs, and routine cancellation only touches routine IDs/channel/test ID.
- `SettingsPage` is the shared host for the notifications center (routine tile, adhan settings, adhkar schedule controls).

### Other relevant features

- **الإعدادات**: settings tile navigation and device notification settings button.
- **الصلاة / الأذان**: `PrayerQuietWindowsProvider` generates quiet windows for routine scheduling using the `adhan` package with hardcoded Alexandria coordinates and Egyptian calculation. It does not read the prayer page's selected governorate/location (`CachedQiblaLocation` / prayer page location state).
- **السبحة (`good_deeds`)**: produces `tasbih` events; its history storage is separate.
- **الإشعارات**: routine scheduler owns channel `routine_reminders` and notification IDs `41000–41062` plus test `41090`; Android manifest includes plugin boot/scheduled receivers and `POST_NOTIFICATIONS` / `SCHEDULE_EXACT_ALARM` permissions.

## 8. Issues and limitations

### Incomplete or missing functionality (verified)

1. **No routine CRUD/customization**: only a fixed enum of three activity types and a single master switch. No user-defined routines, items, times, or per-type controls.
2. **No routine-level daily tracking or completion state**: the app stores raw completion events and computes patterns on demand. There is no routine table, no daily plan, no check-off UI, no streak/progress, and no "done today" state.
3. **Patterns are not persisted**: every info-page load re-queries all events and recomputes patterns. `RoutinePattern`/activity keys are not stored, so historical pattern changes are not retained.
4. **Recording is enabled regardless of feature flag**: adhkar, tasbih, and Quran recorders write to `routine_events` even when `RoutineSettingsStore.enabled == false`. The page copy implies learning is tied to enabling, but events already exist and are used when enabled later.
5. **No automatic reminder refresh after new completion events**: `RefreshRoutineReminders` is only called at app startup (when enabled) and from `RoutineEnableController` on enable/disable/resume. Recording a completion never reschedules notifications, so learned anchor changes do not affect scheduled reminders until the next startup or toggle.
6. **Fixed 7-day notification horizon with a scheduling edge**: `reschedule` schedules only days 0..6 and does not repeat. If the app is not reopened within that window, reminders stop. In the day loop, candidates for `day = 0` that are already past `now` are skipped, so in many cases only 6 future occurrences are scheduled while the 7th day is omitted; the next-occurrence calculation is also done from a midnight reference, not the current instant.
7. **No notification tap handling**: payloads (`activityType` values, `routine_activation_test`) are set but no response callback, launch-details check, or Android routing consumes them. Notifications do not open a relevant screen or record action state.
8. **Quran activity is a manual checkbox, not reading/recitation tracking**: only the Khatma card toggle emits `quran` events. Actual reader page changes, recitation, verse memorization, or audio do not. `durationSeconds` is never set; `count` is only an estimated reading-unit count.
9. **Quran unmark does not retract event**: toggling a completed day off removes it from the Quran prefs set but leaves the row in `routine_events`. Re-completing updates the row's timestamp/id and does not create a separate historical row for the same day.
10. **Adhkar only records whole-category sessions**: completing a single dhikr is persisted in `AdhkarCompletionStore` but does not produce a routine event. Only full category completion emits one. The call is fire-and-forget with no error handling.
11. **Tasbih recording edge cases**:
    - saving to history before completion records a partial-count event and sets `_routineEventRecorded = true`; later reaching the target does not record a completion event,
    - resetting after completion (`resetCount()` / "ابدأ من جديد") does not reset `_routineEventRecorded`, so a second completion in the same started session is not recorded,
    - unlimited target never triggers completion recording; only saving to history records it,
    - the event key is always `tasbih`, ignoring the actual dhikr text.
12. **Unbounded event storage / no purge**: `RoutineEventRepository.purgeBefore` is implemented but never called. There is no retention policy or UI to clear history. Turning the feature off keeps all events.
13. **No account isolation / no sync**: events and enabled flag are device-local. Logout does not clear routine data; multiple accounts on one device share learned history/settings. There is no Firestore/backend integration.
14. **Silent scheduling failures can leave "enabled" state lying**: in `RoutineEnableController._activate()`, `showActivationTest()` and `RefreshRoutineReminders()` failures are caught and only logged; the method still returns `enabled` and the settings flag remains `true`. Users can see the feature enabled with no scheduled reminders. Similarly, the refresh is fire-and-forget at startup.
15. **Permission flow issues**:
    - `startEnable()` only calls `requestPermission()` when `androidSdkInt() >= 33`; on iOS/other platforms `androidSdkInt()` returns `0`, so it skips `requestPermission()` (the iOS request branch in `RoutineNotificationScheduler.requestPermission()` is effectively unreachable from this flow) and jumps to `openNotificationSettings()`.
    - `areNotificationsEnabled()` on iOS returns `permissions?.isEnabled ?? true`, defaulting to allowed when permissions info is null.
    - `RoutineEnableController` instances in the settings tile and info page are separate objects with separate `_busy` flags; concurrent enable flows are not globally serialized.
16. **Hardcoded prayer location/calculation**: `PrayerQuietWindowsProvider` always uses Alexandria (`31.2001, 29.9187`) and Egyptian calculation with Shafi madhab; it does not follow the user's selected prayer location or governorate from the prayer feature. The comment acknowledges this is pending stored user location. It also computes windows for 7 days while the scheduler may schedule only 7 days, with no prayer-time change refresh.
17. **Unused legacy route**: `AppRoutes.intelligentReminders` (`/intelligent-reminders`) is registered in `app_router.dart` via `_featureRoutes` with `destination: null`, rendering a generic shell; no code navigates to it. The real page is `/settings/intelligent-reminders`.
18. **Duplicated code/models**:
    - `RoutineEnableController` enable/resume/disable flow and snackbar handling are duplicated between `IntelligentRemindersSettingsTile` and `IntelligentRemindersInfoPage` (two separate controller instances).
    - Empty `RoutinePattern` construction is duplicated in `LearnRoutinePatterns` and `_LearningStatusCard._emptyPattern`.
    - Learning thresholds (`5`, `3`) are duplicated in `_LearningStatusCard` status text versus `LearnRoutinePatterns` constructor defaults; changing defaults would desynchronize UI text.
    - Activity-name labels/copy are duplicated between `_TrackRow` and scheduler `_copyFor`.
    - No `Activity` model reuse; separate routine/challenge/adkhar models describe overlapping concepts.
19. **Layering/documentation issues**:
    - Domain use cases `GetRoutinePatterns` and `RecordRoutineCompletion` import `data/repositories/drift_routine_event_repository.dart` directly, violating the stated Clean Architecture direction (`ARCHITECTURE.md` says feature code must not cross data/presentation boundaries).
    - `lib/core/notifications/routine_notification_scheduler.dart` imports feature domain entities/use case directly (core depends on feature).
    - `lib/core/database/README.md` incorrectly says `schemaVersion` is `1`.
20. **Test coverage gaps**:
    - No tests for `DriftRoutineEventRepository` queries/upsert/purge.
    - No `v3 → v4` migration test for `routine_events`.
    - No widget tests for `IntelligentRemindersInfoPage`, `IntelligentRemindersSettingsTile`, or the permission sheet.
    - No test for `RoutineNotificationScheduler` scheduling/cancellation IDs, timezone, or payload/tap behavior.
    - No tests for adhkar/tasbih routine-recording integration.
    - No test for refresh-after-source-completion (which does not exist).
21. **Unhandled async errors at source producers**: adhkar/tasbih recorder futures are not awaited/caught; Quran `toggle` awaits the DB write inside the UI toggle without a try/catch. A database failure can surface as an unhandled async error or leave UI state inconsistent with persistence.
22. **Routine notification activation test lifecycle**: `reschedule` cancels only scheduled IDs, not the test notification (`41090`), so the activation test can remain in the tray until the user dismisses it or disables the feature/cancels with `includeTest: true`.

### Verified behavior vs. declared/unimplemented concepts

- Declared `RoutinePattern.confidence`: computed by the learner but not displayed, stored, or used by the planner beyond being part of the object.
- Declared `RoutineEventRepository.since` filter: supported by the repository but never used by production callers.
- Declared `RoutineEventRepository.purgeBefore`: supported but never invoked.
- Declared `RoutineActivityType.quran`: learning/planning/notification copy exist and manual completion events are recorded; there is no automatic Quran reading/recitation completion tracking.
- Declared `RoutinePattern` eligibility and status: UI presents sample thresholds and "clear pattern learned" messaging, but the user cannot act on, edit, or dismiss a learned routine.
- Data folders `data/models` and `data/remote` are empty placeholders (`FOLDER_NOTE.txt`), not implemented models or remote integrations.
