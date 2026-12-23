# تحدي ٣٠ يوم (30-Day Challenge)

Read-only technical audit of the 30-Day Challenge feature in the Wird / Mujahid project. Every statement below describes the current code on disk. Recommendations and confirmed issues are kept separate in the final section.

## 1. Feature overview

### Purpose and actual functionality

The 30-Day Challenge is a **private, single-active personal challenge** stored per signed-in Firebase user in Cloud Firestore.

Its implemented behavior is:

- Start a 30-day challenge with a start date equal to the device's current local calendar date.
- Track **five fixed daily tasks** for each of 30 days:
  1. الصلاة
  2. ورد القرآن
  3. أذكار
  4. عمل صالح
  5. مجاهدة شخصية
- Allow the user to manually toggle only **today's** tasks; past and future days are read-only.
- Derive all counts, percentages, completed days, and streaks from explicit task records rather than storing aggregates.
- Show the current day, today's progress, overall progress out of 150 task slots, a 30-cell day strip, and a completion/achievement screen.
- End a challenge manually (recorded as `abandoned` in Firestore while preserving task records).
- Mirror today's prayer-log state into the `الصلاة` task through `PrayerCommitmentSync` (only when today's prayer checkboxes are toggled in the Prayer feature).

It does **not** currently implement:

- User-authored tasks, notes, or challenge templates.
- Editing past or future days, or backfilling missed days.
- Per-day completion records or persisted streak summaries.
- Any local persistent storage or Drift tables for Challenge.
- Challenge notifications or reminders.
- Challenge history browsing, deletion, or a dedicated “start new challenge” action from the completion screen.
- Automatic completion status persistence (`ChallengeStatus.completed` is declared but never written).
- Automatic completion of the Quran, Adhkar, Good Deed, or Personal Jihad tasks from their source features.

### Screens and states

#### 1. Challenge Introduction — `ChallengeIntroPage` (`/challenge`)

States rendered from `ChallengeState`:

- **Loading** (`ChallengeLoading`): status view “نحضّر تحديك”.
- **Error** (`ChallengeError`): status view with retry action calling `ChallengeCubit.retry()`. Used for stream/write failures and for unauthenticated access.
- **Not started** (`ChallengeNotStarted`):
  - hero card “تحدي ٣٠ يومًا” explaining 30 days / 5 fixed tasks,
  - “كيف يعمل التحدي” three steps, including “لو لم تُكمل يومًا، لا يتوقف التحدي؛ تكمّل من اليوم التالي.”
  - read-only preview of the five tasks (`ChallengeTaskPreviewList`),
  - primary button “ابدأ التحدي”.
- **In progress** (`ChallengeInProgress`):
  - compact “continue” card with “اليوم N من ٣٠”, overall task count out of 150, progress ring, “أكمل التحدي” button, and “إنهاء التحدي” text button.
- **Completed** (`ChallengeCompleted`):
  - completion card “أتممت رحلة الثلاثين يومًا. تقبّل الله منك.”,
  - “عرض إنجازك” button (pushes `/challenge-complete`),
  - “إنهاء التحدي” text button.

The end-challenge action opens a confirmation dialog (“إنهاء التحدي؟”) stating that a new challenge can be started at any time and current progress remains saved. Confirming calls `ChallengeCubit.endActiveChallenge()`.

#### 2. Daily Challenge — `ChallengeDailyPage` (`/challenge-daily`)

When active/in-progress (or completed at day 30 before day 31), shows:

- Header: “اليوم N من ٣٠” with back button.
- “إنجاز اليوم” summary card: count out of 5, progress bar, and progress ring with percentage.
- “مهام اليوم”: five interactive `ChallengeTaskTile` rows mapped to `ChallengeTask.values`; tapping toggles that task for the current day.
- “تقدمك الكلي”: total done out of 150 tasks and overall percentage/progress bar.
- “مسار الثلاثين يومًا”: 30 day cells with legend:
  - مكتمل (all 5 done),
  - جزئي (1–4 done),
  - لم يُسجَّل (0 done and not upcoming),
  - اليوم (current day border),
  - قادم (future day, transparent fill).
- When day 30 has 5/5 tasks and day 31 has not arrived: an additional `_CompletionCard` with “عرض إنجازك” pushing `/challenge-complete`.

Guards/redirects:

- `ChallengeNotStarted` → redirects after the frame to `/challenge`.
- `ChallengeCompleted` **only when `data.day31Arrived`** → redirects to `/challenge-complete`.
- Back button pops if possible, otherwise goes to `/challenge`.

Note: day 30 at 5/5 does not auto-redirect from Daily; it shows the completion card while keeping the daily screen editable until day 31 arrives.

#### 3. Challenge Completion — `ChallengeCompletePage` (`/challenge-complete`)

Guards/redirects:

- `ChallengeNotStarted` → redirects to `/challenge`.
- `ChallengeInProgress` → redirects to `/challenge-daily`.
- Loading/error states use the same status view pattern.
- Only `ChallengeCompleted` renders the completion content.

Content:

- Large animated “٣٠” badge.
- “ما شاء الله، أتممت رحلة الثلاثين يومًا”
- Stats card:
  - أيام مكتملة (`fullyCompletedDays`),
  - مهام منجزة (`totalTasksDone`),
  - أطول سلسلة (`longestFullStreak`),
  with Arabic plural labels from `challengeDaysLabel` / `challengeTasksLabel`.
- Dua card “تقبّل الله منك وثبّتك”.
- Primary button “العودة للرئيسية” navigating to `/home`.

There is no end-challenge or start-new-challenge button on this page.

#### 4. Additional screen in the same feature folder — `MusicChallengePage` (`/music-challenge`)

This screen is **not part of the 30-day challenge data model** and does not read or write Firestore challenge documents or task records. It lives under `lib/features/challenge` and is a separate “music detection / self-discipline” feature:

- App bar title is “جاهد نفسك”, which also appears on the Journey feature and on the home card.
- Uses `MethodChannel('com.example.mujahid/music_detection')` through `MusicDetectionPlatform`.
- Persists only a boolean `self_discipline_active` in `SharedPreferences`.
- Shows status, Android notification-listener/setup controls, 114 surah names, offline Surah availability from native status, and plays offline audio through the native channel.
- No connection to `Challenge`, `TaskRecord`, `ChallengeCubit`, Firestore challenges, or the 30-day lifecycle.

#### 5. Debug preview state

`ChallengeCubitFactory` supports `--dart-define=CHALLENGE_PREVIEW_START_OFFSET=0..30` in debug builds (`challengePreviewStartOffset`). In debug mode with an offset, it uses an in-memory `FakeChallengeRepository` seeded with past-day records and a start date offset from today. Release builds always return null for the preview offset. This is a developer preview mechanism, not production persistence.

## 2. Implementation architecture

### UI screens and widgets

| Layer | Files | Notes |
| --- | --- | --- |
| Pages | `challenge_intro_page.dart`, `challenge_daily_page.dart`, `challenge_complete_page.dart` | Each page wraps `ChallengeCubitScope` around a private view and consumes `ChallengeState` with `BlocBuilder`/`BlocListener`. |
| Shared Challenge widgets | `presentation/challenge_widgets.dart` | `ChallengeCompactHeader`, `ChallengeSectionHeader`, `ChallengeCard`, `ChallengePrimaryButton`, `ChallengeProgressRing`, `ChallengeProgressBar`, `ChallengeTaskPreviewList`, `ChallengeTaskTile`, `ChallengeStatusView`, plus local light/dark palette helpers and animations. |
| Formatting/plural helpers | `challenge_format.dart`, `challenge_plural.dart`, `challenge_navigation.dart` | Task Arabic labels and Arabic-Indic digits; day/task plural labels; post-frame redirect helper. |
| Scope widget | `widgets/challenge_cubit_scope.dart` | Creates one cubit per page/uid, watches auth uid changes, resets repositories on sign-out, and recreates cubit when uid/repository/generation changes. |
| Separate music screen | `pages/music_challenge_page.dart` | Not connected to 30-day challenge models. |

Visual details in `challenge_widgets.dart` are a local copy of Journey's palette/spacing/typography (`kChallengeMaxContentWidth = 720`, dark surface colors, gold/teal accents). The file comments state this is intentional to avoid importing Journey presentation internals.

### Routes and navigation

Defined in `lib/app/router/app_routes.dart` and registered in `lib/app/router/app_router.dart`:

| Route | Name | Builder | Entry points |
| --- | --- | --- | --- |
| `/challenge` | `challenge` | `ChallengeIntroPage` | Home services grid item “تحدي ٣٠ يوم” using `context.go`; redirects from Daily/Complete guards. |
| `/challenge-daily` | `challenge-daily` | `ChallengeDailyPage` | Intro “ابدأ التحدي” / “أكمل التحدي” via `context.push`; completion guards redirect. |
| `/challenge-complete` | `challenge-complete` | `ChallengeCompletePage` | Intro “عرض إنجازك”; Daily completion card via `context.push`; Daily redirect when day 31 arrives. |
| `/music-challenge` | `music-challenge` | `MusicChallengePage(action: query['action'])` | Home self-discipline card via `context.push`; pending native music actions via `MujahidApp._handleMusicAction` using `appRouter.go`. |

Router-level behavior:

- `initialLocation` is `/splash`.
- The global router redirect does not block routes while `Firebase.apps.isEmpty`; once Firebase is initialized it redirects unauthenticated users to `/login`.
- Challenge pages do not have their own route-level auth guard; `ChallengeCubitScope` resolves the current Firebase Auth uid and creates an unauthenticated error cubit when none is available.

### State management

- **`ChallengeCubit`** (`Bloc`/`Cubit`) is the state manager.
  - Constructor starts in `ChallengeLoading`, adds a `WidgetsBindingObserver`, subscribes to `repository.watchActiveChallenge()`, and schedules a midnight timer.
  - On active challenge emission, it subscribes to `watchTaskRecords(challenge.id)`.
  - `ChallengeData.from(...)` recomputes all derived fields using the injected `ChallengeClock`.
  - Emits `ChallengeCompleted` when derived `isComplete`, otherwise `ChallengeInProgress`; emits `ChallengeNotStarted` when no active challenge; emits `ChallengeError` on stream/write failures.
  - `startChallenge()`, `setTask(task, done)`, `endActiveChallenge()`, `retry()`, `refreshForToday()` are the public actions.
  - `didChangeAppLifecycleState(resumed)` calls `refreshForToday()` so date changes while suspended are reflected.
  - Midnight timer recalculates the next local midnight from the clock and refreshes after it fires.
- **`ChallengeState`**: sealed states `ChallengeLoading`, `ChallengeNotStarted`, `ChallengeError(message)`, `ChallengeInProgress(ChallengeData)`, `ChallengeCompleted(ChallengeData)`.
- **`ChallengeData`**: derived immutable snapshot containing challenge, raw records, current day, elapsed days, `day31Arrived`, `canEditToday`, today's completed count/percent/progress/task states, total tasks done, overall percent/progress, fully completed days, longest full streak, day30 completion flag, `isComplete`, and 30 `ChallengeDayEntry` entries.
- **`ChallengeCubitScope`**: creates one `ChallengeCubit` per page (not a global singleton). Repositories are shared per uid through `ChallengeCubitFactory`, so separate pages see the same Firestore data/streams.
  - If `uid` is omitted, it resolves `FirebaseAuth.currentUser?.uid` through `ChallengeCubitFactory.resolveUid()` and subscribes to `watchUid()`.
  - On `uid == null`, it calls `ChallengeCubitFactory.reset()` to drop cached fake repositories; all uid changes increment a generation key to recreate the cubit.
  - If resolution yields no uid, it creates `ChallengeCubit.unauthenticated()` which emits a fixed Arabic error message.

### Controllers and business logic

There is no separate controller class beyond `ChallengeCubit`. Core business rules live in:

- `lib/features/challenge/domain/challenge_constants.dart`:
  - `kChallengeDayCount = 30`
  - `kChallengeTasksPerDay = 5`
  - `kChallengeTotalTaskSlots = 150`
- `lib/features/challenge/domain/services/challenge_derived.dart`:
  - local-date-only calendar arithmetic (`challengeDateOnly`, `challengeElapsedDays`, `challengeCurrentDay`, `challengeCanEditToday`, `challengeDay31Arrived`),
  - daily task counting/percentages (`challengeDayTaskCount`, `challengeDayPercent`, `challengeTodayTaskCount`, `challengeTodayPercent`),
  - completion predicates (`challengeDayFullyCompleted`, `challengeDay30FullyCompleted`, `challengeIsComplete`),
  - totals/aggregates (`challengeTotalTasksDone`, `challengeOverallProgress`, `challengeOverallPercent`, `challengeFullyCompletedDays`, `challengeLongestFullStreak`),
  - latest-record deduplication by `(dayIndex, task)` where later records win.
- `ChallengeCubit` bridges UI actions to the repository and recomputes `ChallengeData`.
- `ChallengeCubitFactory` (`di/challenge_cubit_factory.dart`) selects and caches repositories:
  - debug preview offset non-null → `createDebugChallengeRepository`,
  - `Firebase.apps.isEmpty` → `createDebugChallengeRepository` (empty fake unless preview offset set),
  - otherwise → `FirestoreChallengeRepository(uid: uid)`.
  - Caches one repository per uid, resets/disposes when uid changes, exposes `resolveUid()` and `watchUid()` using `FirebaseAuth`/auth datasource/user state, and `reset()` for tests/sign-out.

### Models and data structures

All models are immutable Dart classes/enums; there are no generated local database models for Challenge.

- `Challenge` (`domain/entities/challenge.dart`):
  - `id`, `status` (`ChallengeStatus`), `startedAt` (exact DateTime), `startDate` (local date-only DateTime),
  - `isActive` getter, `copyWith`, equality/hashCode/toString.
- `ChallengeStatus`: `active`, `completed`, `abandoned`.
- `TaskRecord` (`domain/entities/task_record.dart`):
  - `dayIndex` (1-based, 1..30), `task` (`ChallengeTask`), `done` bool, `source` (`ChallengeTaskSource`, default `manual`).
- `ChallengeTask`: `prayer`, `quran`, `azkar`, `goodDeed`, `personalJihad` (enum order is display order).
- `ChallengeTaskSource`: `manual`, `prayerLog`.
- `ChallengeDayEntry` and `ChallengeData` (presentation state).
- Firestore mapping constants in `challenge_firestore_mapper.dart`:
  - task keys: `prayer`, `quran`, `azkar`, `good_deed`, `personal_jihad`,
  - status values: `active`, `completed`, `abandoned`,
  - source values: `manual`, `prayer_log`.

Only `Challenge` and `TaskRecord` are persisted; `ChallengeData` and all aggregates are derived in memory.

### Services and repositories

- **`ChallengeRepository`** (`domain/repositories/challenge_repository.dart`): abstract contract:
  - `watchActiveChallenge() → Stream<Challenge?>`,
  - `startChallenge() → Future<Challenge>`,
  - `endActiveChallenge() → Future<void>`,
  - `setTask(dayIndex, task, done) → Future<void>`,
  - `watchTaskRecords(challengeId) → Stream<List<TaskRecord>>`.
- **`FirestoreChallengeRepository`** (`data/repositories/firestore_challenge_repository.dart`):
  - production repository,
  - awaits `AppBootstrap.ready` before resolving `FirebaseFirestore.instance` (unless an override is injected),
  - writes challenges/tasks through Firestore SDK (offline writes queued by SDK; no custom sync layer),
  - enforces lifecycle rules on the client before writes.
- **`FakeChallengeRepository`** (`data/repositories/fake_challenge_repository.dart`):
  - in-memory broadcast streams/maps for tests, debug previews, and no-Firebase contexts,
  - supports `seedChallenge`, `seedActiveChallenge`, `seedRecords` helpers that bypass current-day checks for tests.
- **`createDebugChallengeRepository` / `challengePreviewStartOffset`** (`data/repositories/challenge_debug_preview.dart`): debug/preview seeding.
- **`ChallengeFirestorePaths` / mapper functions** (`data/remote/challenge_firestore_mapper.dart`): the single place that defines Firestore paths, field names, enum/string conversions, record IDs, and document-to-domain validation.
- **`PrayerCommitmentSync`** (`lib/features/prayer/data/prayer_commitment_sync.dart`): cross-feature bridge that reads the active challenge and writes the `prayer` task from today's prayer log. It also mirrors into Journey.
- **No local services or Drift repositories** exist for Challenge.

### Local Drift database

Challenge has **no Drift tables, columns, queries, or migrations**.

- `lib/features/challenge/data/local/` contains only `FOLDER_NOTE.txt`.
- `lib/core/database/app_database.dart` registers only `ThrowawayEntries`, `Adhkar`, `LocalMetadata`, `QuranSurahs`, `QuranAyahs`, and `RoutineEvents`; no challenge table exists.
- The only local storage item under the challenge folder is unrelated to the 30-day challenge: `MusicChallengePage` writes `self_discipline_active` to `SharedPreferences`.

### Backend and external APIs

- The 30-day challenge uses **Cloud Firestore** under the signed-in user's path via `cloud_firestore`.
- Firebase initialization happens in `main.dart` (`Firebase.initializeApp`, `FirebaseFirestore.instance.settings = Settings(persistenceEnabled: true)`), with `AppBootstrap.ready` used by the Firestore repository before resolving the instance.
- Debug-only emulator connection is possible through `AppBootstrap.connectToEmulatorsIfEnabled()` when `USE_FIRESTORE_EMULATOR` is defined in debug mode; the app connects Firestore on port 8080 and Auth on 9099.
- There are **no Cloud Functions** for Challenge in `functions/src`; the functions package only handles Fajr Companions features.
- Firebase Authentication supplies identity; only the signed-in owner can read/write the user's challenge paths via `firestore.rules`.
- Firestore composite index for `challenges`: `status ASC, startedAt DESC` in `firestore.indexes.json`.
- No custom backend API, local sync queue, or server-side aggregation exists.

## 3. Challenge lifecycle

### How a challenge starts

1. User opens `/challenge` while no active challenge exists (`ChallengeNotStarted`).
2. User taps “ابدأ التحدي” on `ChallengeIntroPage`.
3. `_startChallenge` calls `ChallengeCubit.startChallenge()`.
4. Cubit calls `repository.startChallenge()`.
5. `FirestoreChallengeRepository.startChallenge()`:
   - reads the clock (`_clock()`, default `DateTime.now`),
   - queries the most recent active challenge,
   - creates a new Firestore document reference via `challengesOf(...).doc()`,
   - constructs `Challenge` with:
     - `id = reference.id`,
     - `status = active`,
     - `startedAt = now`,
     - `startDate = challengeDateOnly(now)` (local date without time),
   - builds a Firestore batch that updates any previous active challenge to `status: abandoned, updatedAt: now` and creates the new challenge document with fields `id`, `startedAt`, `status`, `updatedAt`,
   - commits the batch.
6. On success, the intro pushes `/challenge-daily`.
7. If no uid is available the cubit emits an error; if the repository throws, the intro receives `ChallengeError` and does not navigate.

This is entirely manual and triggered by the button. The UI does not automatically start a challenge on first open.

### How its starting date is determined

- `startedAt` is the device clock time at `startChallenge()` (client-side); the app does not use a server timestamp.
- `startDate` is **not stored in Firestore**. On read, `challengeFromData` converts the stored `startedAt` timestamp via `timestamp.toDate()` and then applies local `challengeDateOnly`.
- Day arithmetic uses local calendar dates (converted to UTC date components for subtraction), not elapsed 24-hour durations:
  - `challengeElapsedDays(startDate, clock)` returns calendar days from start date to the clock's local date,
  - start date is day 1 with elapsed 0,
  - day advances at local midnight,
  - `challengeCurrentDay` is `elapsed + 1` clamped to 1..30 (day 31 and later still report day 30 for display),
  - `challengeDay31Arrived` is `elapsed >= 30`,
  - `challengeCanEditToday` is `elapsed >= 0 && elapsed < 30`.
- Device clock and timezone changes affect derived day numbers because the start date is reconstructed from the stored instant in the device's local timezone.

### How daily tasks are represented

- Five fixed `ChallengeTask` enum values; labels in `kChallengeTasks` are hardcoded Arabic strings in the same order.
- There are no per-day task documents pre-created. Task records exist only after an explicit toggle/write.
- Each explicit change is a `TaskRecord`:
  - `dayIndex`: 1..30,
  - `task`: one of the five tasks,
  - `done`: true or false (unchecking writes an explicit `done: false` record),
  - `source`: `manual` by default; `prayerLog` exists in the model/mapper but is not written by the current repository (see Issues).
- In Firestore, each record is stored at a deterministic document ID `{two-digit dayIndex}_{taskKey}` under `challenge_task_records`, with merge semantics so repeated writes update the same document.
- The daily UI maps `ChallengeTask.values[task]` to `ChallengeTaskTile`; only the current day's states are interactive.

### How daily progress is calculated

All calculations are client-side from the latest record per `(dayIndex, task)`:

- `challengeDayTaskCount(records, dayIndex)`: number of tasks with `done == true` for that day (0 for out-of-range days).
- `challengeDayPercent`: `round(count / 5 * 100)`.
- `challengeTodayTaskCount`: same as day count using `challengeCurrentDay`; returns 0 if elapsed days < 0.
- `challengeTodayPercent`: `round(todayCount / 5 * 100)`.
- `ChallengeData.todayProgress`: `todayCompletedCount / 5`.
- `ChallengeData.todayTaskStates`: boolean list in `ChallengeTask.values` order for the current day.
- Day strip `ChallengeDayEntry` for each day 1..30:
  - `completedCount` for the day,
  - `isToday` when day31 has not arrived and day == currentDay,
  - `isUpcoming` when day31 has not arrived and day > currentDay.

### How completed days are recorded

- There is **no separate completed-days document or table**.
- A day is considered fully completed when all five tasks have `done == true`:
  - `challengeDayFullyCompleted(records, dayIndex)` checks the count equals `kChallengeTasksPerDay`.
- `ChallengeData.fullyCompletedDays` counts all days 1..30 with 5/5 done.
- `challengeLongestFullStreak` finds the longest consecutive run of fully completed days; any partial/skipped day breaks the streak.
- The 30-day strip marks complete (5/5), partial (1–4), not recorded (0), today, or upcoming.
- There is no “missed” record or status written for days that pass without tasks.

### How overall progress is calculated

- `challengeTotalTasksDone`: count of latest records where `done == true` (each `(dayIndex, task)` counted once).
- `challengeOverallProgress`: `done / 150`, clamped to `0..1`.
- `challengeOverallPercent`: rounded percentage.
- The denominator remains 150 regardless of how many days have elapsed or been missed.
- The UI displays overall progress on the intro in-progress card and on the Daily page; the completion page displays fully completed days, total tasks done, and longest full streak instead of an overall percentage.

### What happens when a day is missed

- Missing a day does not stop, reset, or fail the challenge automatically. The UI copy explicitly says the challenge continues from the next day.
- Once a day has passed, its records are read-only:
  - repository `setTask` rejects non-current days with `StateError`,
  - `challengeCanEditToday` becomes false after day 30 (elapsed >= 30).
- Past days with no records remain “لم يُسجَّل”; partial days remain “جزئي”; there is no backfill action.
- Overall progress and completed-day counts are unaffected by missing days beyond the missing done slots; the denominator stays 150.
- There is no notification or punishment for a missed day.

### How the challenge ends

Two derived completion conditions exist in `challengeIsComplete`:

1. **Day 30 fully completed**: `challengeDay30FullyCompleted` is true when day 30 has arrived (`elapsed >= 29`) and all five day-30 tasks are done.
2. **Day 31 arrived**: `challengeDay31Arrived` is true when `elapsed >= 30`, regardless of how many tasks were completed.

Behavior around completion:

- At day 30 with 5/5, the cubit emits `ChallengeCompleted`; the intro shows the completed card, the Daily page keeps showing the day with a completion card (not auto-redirect because day 31 has not arrived), and the Complete page is reachable.
- Because day 30 is still editable while `elapsed < 30`, unchecking a day-30 task can move the state back from `ChallengeCompleted` to `ChallengeInProgress` before day 31 arrives.
- At day 31, editing is locked, and opening `/challenge-daily` redirects to `/challenge-complete`. Day 31 arrival alone completes even an empty run with zero tasks (confirmed by tests).
- **No code writes `status: completed` to Firestore.** The challenge document remains `active` after completion is derived. Only starting a new challenge or pressing “إنهاء التحدي” writes a status change, and that change is `abandoned`.
- `endActiveChallenge()` (`إنهاء التحدي`) updates the document to `status: abandoned` and `updatedAt`; it does not delete the challenge document or its task records. After this, the active stream yields null and the intro returns to `NotStarted`, where “ابدأ التحدي” appears again.
- The completion screen itself offers only “العودة للرئيسية”; to start another challenge from a completed run, the user must return to `/challenge` and use “إنهاء التحدي” (available on the completed card), then press “ابدأ التحدي”.

### Restarting or repeating a challenge

- Repeating is supported **manually** by ending the current challenge and starting a new one. The repository's `startChallenge` itself also abandons any previously active challenge in the same batch, so it can safely create a new run even if an active one exists, but the UI only exposes “ابدأ التحدي” when the state is `ChallengeNotStarted`.
- `endActiveChallenge` keeps old task records in Firestore; a subsequent start creates a new challenge document with a new ID and a fresh day 1.
- Old challenges are not shown anywhere in the UI; there is no history list and no repository method in the app UI for watching/listing abandoned or completed challenges (although `watchTaskRecords(challengeId)` exists).
- There is no delete operation for challenges/task records in the repository or Firestore rules.
- The debug preview offset can be changed and rerun to view different days, but that uses an in-memory fake, not a user's persisted challenge.

### Manual vs automatic operations

| Operation | Current trigger |
| --- | --- |
| Start challenge | Manual: “ابدأ التحدي” button |
| Toggle a daily task | Manual: tap a `ChallengeTaskTile` (today only) |
| Mirror prayer task | Automatic only when today's prayer checkbox is toggled in Prayer feature; writes `prayer` task as all-five-prayers complete |
| End challenge | Manual: “إنهاء التحدي” + confirmation dialog |
| Mark status `completed` | Not implemented anywhere (only derived UI state) |
| Mark status `abandoned` | Manual end challenge or starting another challenge via repository batch |
| Start a new challenge from completion screen | Not implemented; must return to intro, end challenge, then start |
| Backfill a missed day | Not implemented |
| Notifications/reminders | Not implemented for Challenge |

## 4. Database and persistence

### Drift database

There are **no relevant Drift tables** for the 30-day challenge.

- `lib/core/database/app_database.dart` defines `schemaVersion = 4` with tables: `ThrowawayEntries`, `Adhkar`, `LocalMetadata`, `QuranSurahs`, `QuranAyahs`, and `RoutineEvents`.
- No challenge table, column, relationship, query, or migration exists.
- `lib/features/challenge/data/local/` contains only `FOLDER_NOTE.txt`.
- Therefore there are no local challenge database operations to document.
- The `self_discipline_active` SharedPreferences boolean written by `MusicChallengePage` is for the separate music-detection screen, not for 30-day challenge progress.

### Cloud Firestore layout

The schema is defined in one place: `lib/features/challenge/data/remote/challenge_firestore_mapper.dart`.

#### Challenge document

Path: `users/{uid}/challenges/{challengeId}`

| Field | Firestore type | Written by | Notes |
| --- | --- | --- | --- |
| `id` | string | `challengeToData` | Same as the generated document ID; mapper falls back to document ID if malformed/empty. |
| `startedAt` | Timestamp | `challengeToData` | Exact instant from client clock; used to derive local `startDate` on read. |
| `status` | string | create/update | `active`, `completed`, or `abandoned`. App writes `active` on create and `abandoned` on end/start-new; `completed` is never written by current app code. |
| `updatedAt` | Timestamp | create/update | Set on create and on status updates. |

Not stored: `startDate` (derived), end/completion timestamps, task catalog, user-visible title/notes, or aggregates.

#### Task record document

Path: `users/{uid}/challenges/{challengeId}/challenge_task_records/{recordId}`

| Field | Firestore type | Notes |
| --- | --- | --- |
| `challengeId` | string | Parent challenge ID. |
| `dayIndex` | int | 1..30; mapper rejects outside range. |
| `taskKey` | string | `prayer`, `quran`, `azkar`, `good_deed`, or `personal_jihad`. |
| `done` | bool | Explicit checked/unchecked state. |
| `source` | string | `manual` or `prayer_log`; mapper defaults unknown/missing source to `manual`. Current writes always produce `manual`. |
| `updatedAt` | Timestamp | Client clock time of last write. |

Document ID: `challengeTaskRecordId(dayIndex, task)` = `{dayIndex padded to 2 digits}_{taskKey}` (for example `07_prayer`). This is deterministic, so repeated writes to the same day/task use `set(..., SetOptions(merge: true))`.

#### Relationships

- Challenge document is the parent of its `challenge_task_records` subcollection by path.
- No foreign keys or joins to other features; `challengeId` on the task record duplicates the parent document ID.
- No link to Journey, Routine, Prayer, Auth profile, or Quran records besides the `uid` path owner.
- Task record `source` is informational metadata; no link to a prayer-log document.

### Queries and database operations

Implemented in `FirestoreChallengeRepository` and mapper:

1. **Active challenge query** (`watchActiveChallenge` / `_activeChallenge`):
   ```text
   challengesOf(firestore, uid)
     .where('status', isEqualTo: 'active')
     .orderBy('startedAt', descending: true)
     .limit(1)
     .snapshots()  // or .get() for writes
   ```
   Maps the first document with `challengeFromData`; malformed documents map to null, so they appear as “no active challenge”.

2. **Task records query** (`watchTaskRecords(challengeId)`):
   ```text
   taskRecordsOf(firestore, uid, challengeId)
     .orderBy('dayIndex')
     .snapshots()
   ```
   - Maps each document via `taskRecordFromData`; malformed records are skipped.
   - Firestore returns day order; the repository additionally sorts by `dayIndex`, then `task.index` (domain display order).
   - Returns an unmodifiable list.

3. **Start challenge** (`startChallenge`):
   - Resolves Firestore, gets active challenge via query.
   - Creates new `challenges/{autoId}` reference with `id`, `startedAt`, `status: active`, `updatedAt`.
   - Uses a Firestore batch: if a previous active exists, `batch.update` its document with `challengeStatusData(abandoned, now)`; `batch.set` the new challenge document; commits atomically (works offline via SDK queue).
   - Returns the new `Challenge` domain object immediately.

4. **End active challenge** (`endActiveChallenge`):
   - Gets active challenge; throws `StateError` if none.
   - Updates only `status: abandoned` and `updatedAt` on the active challenge document.
   - Keeps all task records and the challenge document.

5. **Set task** (`setTask(dayIndex, task, done)`):
   - Gets active challenge; throws `StateError` if none.
   - Validates `dayIndex` in 1..30 (`RangeError` otherwise).
   - Validates `challengeCanEditToday(active.startDate, _clock)` (throws `StateError` when day 31 has arrived or date is before start).
   - Validates `dayIndex == challengeCurrentDay(active.startDate, _clock)` (throws `StateError` for past/future days).
   - Writes `taskRecordToData(...)` to the deterministic task record document with `SetOptions(merge: true)` and `source` defaulting to `manual`.

6. **Mapping functions**:
   - `challengeFromData`: requires `startedAt` Timestamp and known `status`; returns null otherwise; derives `startDate`.
   - `challengeToData`: builds creation fields including `id`, `startedAt`, `status`, `updatedAt`.
   - `challengeStatusData`: builds only `status`, `updatedAt`.
   - `taskRecordFromData`: requires int `dayIndex` in 1..30, known `taskKey`, bool `done`; unknown/missing `source` falls back to `manual`; returns null on malformed.
   - `taskRecordToData`: builds `challengeId`, `dayIndex`, `taskKey`, `done`, `source`, `updatedAt`.
   - Enum/string conversion helpers for task, status, source; `challengeTaskRecordId`.

7. **Security rules and indexes**:
   - `firestore.rules` permits read for `self(uid)` and create/update for `self(uid)` on challenge documents; status must be one of `active`, `completed`, `abandoned`. There is no `delete` rule.
   - Task record rules require owner, `dayIndex` 1..30, valid task key, bool `done`, and source `manual`/`prayer_log`; no delete rule.
   - `firestore.indexes.json` defines the composite index `challenges` on `status ASC, startedAt DESC` used by the active query.
   - No Cloud Functions read, write, or aggregate challenge data.

### How challenge data is stored and retrieved

- Storage: per-user Firestore document plus subcollection of explicit task records.
- Retrieval: `watchActiveChallenge()` streams the newest active challenge; `watchTaskRecords(id)` streams all task records for that challenge.
- Progress is not stored; every screen recomputes it from the records and the current clock using `challenge_derived.dart`.
- The local in-memory `FakeChallengeRepository` is used in tests/debug previews/no-Firebase contexts and does not persist across app restarts.
- `Settings(persistenceEnabled: true)` is set in `main.dart`, so Firestore SDK disk persistence/offline write queuing is expected for mobile; there is no separate application-level local database or migration system for Challenge.

### Shared completion/progress infrastructure

Challenge does **not** share a completion or progress store with any other feature:

- Journey uses separate Firestore collections (`users/{uid}/journeys/{id}` and `journey_day_records/{date}`) with its own `DayAnswer` model and derived logic.
- Intelligent Reminders uses local Drift `routine_events` and in-memory pattern learning; it does not read challenge records.
- Adhkar completion is in `SharedPreferences`; tasbih history is in `SharedPreferences`; Quran wird completion is in `SharedPreferences` and routine events; prayer log is in `SharedPreferences`.
- The only cross-feature bridge is `PrayerCommitmentSync`, which writes from the prayer log into the active Challenge and the active Journey separately. Challenge still has its own storage, models, and derivation.

## 5. File map

| File Path | Responsibility | Role in Challenge |
| --- | --- | --- |
| `lib/features/challenge/domain/challenge_constants.dart` | Constants for 30 days, 5 tasks/day, 150 total slots | Domain constants |
| `lib/features/challenge/domain/entities/challenge.dart` | `ChallengeStatus` enum and `Challenge` entity (`id`, status, startedAt, startDate) | Core challenge model |
| `lib/features/challenge/domain/entities/task_record.dart` | `ChallengeTask` enum, `ChallengeTaskSource` enum, `TaskRecord` entity | Daily task model |
| `lib/features/challenge/domain/repositories/challenge_repository.dart` | Abstract repository contract for active stream, start/end, set task, task records stream | Domain persistence boundary |
| `lib/features/challenge/domain/services/challenge_derived.dart` | Pure date math, daily/overall progress, completion predicates, full-day/streak calculations | Core business logic |
| `lib/features/challenge/data/remote/challenge_firestore_mapper.dart` | Firestore paths, field/status/task/source constants, deterministic IDs, document mapping/validation | Firestore schema and mapping |
| `lib/features/challenge/data/repositories/firestore_challenge_repository.dart` | Firestore implementation of ChallengeRepository with batch start/end, task writes, streams | Production persistence |
| `lib/features/challenge/data/repositories/fake_challenge_repository.dart` | In-memory repository and seeding helpers for tests/previews | Test/preview persistence |
| `lib/features/challenge/data/repositories/challenge_debug_preview.dart` | Debug-only `CHALLENGE_PREVIEW_START_OFFSET` guard and seeded fake factory | Debug preview |
| `lib/features/challenge/data/music_detection_platform.dart` | MethodChannel wrapper for native music detection/offline Surah playback | Separate music challenge integration (not 30-day challenge) |
| `lib/features/challenge/di/challenge_cubit_factory.dart` | Per-uid repository cache/selection, auth uid resolution/watch, cubit creation/reset | Dependency composition |
| `lib/features/challenge/presentation/challenge_format.dart` | Arabic task labels and Arabic-Indic digit conversion | Presentation helpers |
| `lib/features/challenge/presentation/challenge_plural.dart` | Arabic day/task plural labels | Presentation helpers |
| `lib/features/challenge/presentation/challenge_navigation.dart` | Post-frame `context.go` redirect helper | Navigation helper |
| `lib/features/challenge/presentation/challenge_widgets.dart` | Challenge palette/theme helpers, header, cards, buttons, progress bar/ring, task preview/tile, status view | Shared UI components |
| `lib/features/challenge/presentation/pages/challenge_intro_page.dart` | Intro states (loading/error/not started/in progress/completed), start/end flows, preview | Intro UI |
| `lib/features/challenge/presentation/pages/challenge_daily_page.dart` | Daily summary, task toggles, overall progress, 30-day strip, completion card, redirects | Daily UI |
| `lib/features/challenge/presentation/pages/challenge_complete_page.dart` | Completion badge, stats, dua, home action, guards | Completion UI |
| `lib/features/challenge/presentation/pages/music_challenge_page.dart` | Separate music-detection self-discipline screen (“جاهد نفسك” app bar) | Separate screen in challenge folder, not 30-day challenge |
| `lib/features/challenge/presentation/state/challenge_state.dart` | `ChallengeDayEntry`, `ChallengeData` derived snapshot, sealed `ChallengeState` classes | Presentation state |
| `lib/features/challenge/presentation/state/challenge_cubit.dart` | Stream lifecycle, actions, lifecycle/midnight refresh, derived emission | Presentation state controller |
| `lib/features/challenge/presentation/widgets/challenge_cubit_scope.dart` | Per-page cubit provider, uid resolution/auth changes, repository reset | Cubit creation/scope |
| `lib/features/challenge/domain/entities/FOLDER_NOTE.txt` | Placeholder note | Placeholder |
| `lib/features/challenge/domain/repositories/FOLDER_NOTE.txt` | Placeholder note | Placeholder |
| `lib/features/challenge/domain/use_cases/FOLDER_NOTE.txt` | Placeholder note (no use-case files exist) | Placeholder |
| `lib/features/challenge/presentation/pages/FOLDER_NOTE.txt`, `presentation/state/FOLDER_NOTE.txt`, `presentation/widgets/FOLDER_NOTE.txt` | Placeholder notes | Placeholders |
| `lib/features/challenge/data/local/FOLDER_NOTE.txt`, `data/models/FOLDER_NOTE.txt`, `data/remote/FOLDER_NOTE.txt`, `data/repositories/FOLDER_NOTE.txt` | Placeholder notes; no local DB or extra model files | Placeholders |
| `lib/main.dart` | Firebase initialization, Firestore persistence settings, app bootstrap | App-wide prerequisite |
| `lib/app/app_bootstrap.dart` | `AppBootstrap.ready` future and debug Firestore/Auth emulator connection | App-wide prerequisite |
| `lib/app/router/app_routes.dart` | Route string constants including challenge/music challenge | Navigation constants |
| `lib/app/router/app_router.dart` | Registers challenge/music routes and auth redirect rules | Navigation wiring |
| `lib/app/mujahid_app.dart` | Handles pending music action and routes to `/music-challenge`; sets music action handler | Separate music challenge wiring |
| `lib/features/home/presentation/pages/home_page.dart` | Services grid entry “تحدي ٣٠ يوم” → `/challenge`; self-discipline card → `/music-challenge` | Discovery/entry UI |
| `lib/shared/widgets/feature_page_shell.dart` | Shared page shell/bottom navigation used by challenge pages | Shared UI dependency |
| `lib/shared/widgets/mujahid_bottom_navigation_bar.dart` | Bottom navigation used by the shell | Shared UI dependency |
| `lib/features/prayer/data/prayer_commitment_sync.dart` | Mirrors today's prayer log into active Challenge (`prayer` task) and Journey | Cross-feature sync |
| `lib/features/prayer/presentation/pages/prayer_page.dart` | Prayer log UI; calls `PrayerCommitmentSync.sync` when today's prayer is toggled | Prayer sync trigger |
| `lib/features/prayer/data/prayer_tracker.dart` | Local SharedPreferences prayer log read by prayer page | Upstream prayer state |
| `lib/features/auth/data/repositories/auth_repository_impl.dart`, `lib/features/auth/data/datasources/firebase_auth_datasource.dart` | Auth repository/datasource used by `ChallengeCubitFactory` for uid/session access | Shared auth dependency |
| `firestore.rules` | Owner-only Firestore rules for challenges and task records | Backend security |
| `firestore.indexes.json` | Composite index for active challenge query | Backend query index |
| `test/features/challenge/domain/challenge_derived_test.dart` | Tests date boundaries, progress, completion, streaks | Unit tests |
| `test/features/challenge/data/fake_challenge_repository_test.dart` | Tests start/end, current-day writes, seeding, streams | Repository tests |
| `test/features/challenge/data/challenge_firestore_mapper_test.dart` | Tests document mapping, field names, IDs, malformed data | Mapper tests |
| `test/features/challenge/data/challenge_debug_preview_test.dart` | Tests debug preview guard/release safety | Preview tests |
| `test/features/challenge/presentation/state/challenge_cubit_test.dart` | Tests cubit loading/not-started/in-progress/completed, midnight, errors, uid isolation | State tests |
| `test/features/challenge/presentation/challenge_pages_test.dart` | Widget tests for intro/daily/complete states, toggles, end flow, guards, RTL/theme, semantics, responsive layouts | UI tests |
| `test/features/challenge/presentation/challenge_format_test.dart` | Tests Arabic-Indic digits and task label order | Presentation tests |
| `test/features/challenge/presentation/challenge_plural_test.dart` | Tests Arabic day/task plural grammar | Presentation tests |
| `test/features/prayer/data/prayer_commitment_sync_test.dart` | Tests prayer mirroring into challenge and journey | Cross-feature tests |

## 6. End-to-end data flow

### A. Load and display the Challenge intro

```text
User opens /challenge
  └─ ChallengeIntroPage builds ChallengeCubitScope(uid: null)
      ├─ ChallengeCubitFactory.resolveUid()
      │    └─ Firebase.apps is non-empty ? FirebaseAuth.currentUser?.uid : null
      ├─ ChallengeCubitFactory.watchUid() subscribes to auth state changes
      └─ uid available
          └─ ChallengeCubitFactory.create(uid)
              ├─ repositoryFor(uid) → FirestoreChallengeRepository(uid)
              └─ ChallengeCubit(repository)
                  ├─ state = ChallengeLoading
                  ├─ watchActiveChallenge().listen(...)
                  │    └─ Firestore query: status == active, orderBy startedAt desc, limit 1
                  │        └─ snapshot → challengeFromData → Challenge? or null
                  ├─ if null: emit ChallengeNotStarted
                  └─ if challenge:
                      ├─ watchTaskRecords(challenge.id).listen(...)
                      │    └─ Firestore subcollection ordered by dayIndex → TaskRecord list
                      └─ ChallengeData.from(challenge, records, clock)
                          └─ emit ChallengeInProgress or ChallengeCompleted
                              └─ BlocBuilder renders Intro state
```

If uid resolution returns null, `ChallengeCubitScope` creates `ChallengeCubit.unauthenticated()`, which emits `ChallengeError` with the sign-in message.

### B. Start a challenge

```text
User taps “ابدأ التحدي” on Intro
  └─ _startChallenge → context.read<ChallengeCubit>().startChallenge()
      └─ FirestoreChallengeRepository.startChallenge()
          ├─ now = _clock()
          ├─ query active challenge
          ├─ new challenges/{docId} with {id, startedAt: Timestamp(now), status: active, updatedAt}
          ├─ batch:
          │    ├─ if previous active: update previous doc {status: abandoned, updatedAt: now}
          │    └─ set new doc
          └─ batch.commit()
  ├─ on success (not ChallengeError): push /challenge-daily
  │    └─ Daily page creates its own ChallengeCubitScope/ChallengeCubit
  │        └─ same cached FirestoreChallengeRepository(uid)
  │            └─ active snapshot + empty task records stream
  │                └─ ChallengeData.from → todayDay 1, 0/5, 0/150
  └─ on failure: state ChallengeError; Intro shows retry status view (no navigation)
```

### C. Toggle a daily task

```text
User taps a ChallengeTaskTile on Daily
  └─ onChanged(!value) → ChallengeCubit.setTask(ChallengeTask.values[i], newValue)
      ├─ if no active challenge: emit ChallengeNotStarted; return
      ├─ currentDay = challengeCurrentDay(challenge.startDate, _clock)
      └─ FirestoreChallengeRepository.setTask(currentDay, task, done)
          ├─ fetch active challenge; checks existence, day range, canEditToday, day == currentDay
          └─ task record doc set(merge: true):
               {challengeId, dayIndex, taskKey, done, source: manual, updatedAt: Timestamp(now)}
                at challenge_task_records/{paddedDay}_{taskKey}
      ├─ Firestore stream emits updated task record list
      ├─ ChallengeCubit._records = records; _emitReady()
      │    └─ ChallengeData.from recomputes today count/percent/strip/overall
      └─ UI rebuilds summary, task check state, overall bar, strip cell
```

Error handling:

- `RangeError` → cubit emits `ChallengeError`.
- `StateError` (e.g., midnight changed the day or challenge disappeared) → cubit re-emits current ready state or `ChallengeNotStarted` without a destructive error.
- Other errors → `ChallengeError` with retry action.

### D. Day rollover and completion

```text
Local midnight passes while app is open
  └─ ChallengeCubit._midnightTimer fires
      ├─ refreshForToday() → ChallengeData.from with new clock date
      └─ _scheduleMidnightRefresh() schedules next midnight
App resumes after being suspended
  └─ didChangeAppLifecycleState(resumed) → refreshForToday()
      └─ new day calculations; yesterday becomes read-only via repository checks
Day 30 5/5 reached
  └─ ChallengeData.isComplete true → emit ChallengeCompleted(data)
      └─ Intro shows completed card; Daily stays with completion card
Day 31 arrives (elapsed >= 30)
  └─ ChallengeData.day31Arrived true, canEditToday false, isComplete true
      ├─ Daily redirect target → /challenge-complete after frame
      └─ Complete page shows stats + “العودة للرئيسية”
```

### E. End and repeat a challenge

```text
User taps “إنهاء التحدي” on Intro
  └─ confirmation AlertDialog
      ├─ cancel → no action
      └─ confirm → ChallengeCubit.endActiveChallenge()
          └─ FirestoreChallengeRepository.endActiveChallenge()
              ├─ active query; if none throws StateError
              └─ update challenge doc {status: abandoned, updatedAt: now}
                  (task records untouched)
  └─ active stream yields null → emit ChallengeNotStarted
      └─ Intro shows “ابدأ التحدي”
User taps “ابدأ التحدي”
  └─ new challenge doc created; old abandoned doc + records retained in Firestore
```

### F. Prayer-log sync into Challenge

```text
User toggles a prayer checkbox on Prayer page (for today)
  └─ PrayerTracker.setChecked(date, index, value) persists locally in SharedPreferences
  └─ if requestedDate == today:
      └─ PrayerCommitmentSync.sync(day: today, prayers: updatedList)
          ├─ resolve uid (ChallengeCubitFactory.resolveUid, 3 retries of 150ms)
          ├─ active challenge = await challenge.watchActiveChallenge().first
          ├─ if active != null:
          │    ├─ dayIndex = local date difference(day, startDate) + 1
          │    ├─ if 1..30:
          │    │    └─ challenge.setTask(dayIndex, ChallengeTask.prayer, allFiveTrue)
          │    │         └─ same validation/write path as manual tasks
          │    └─ (if dayIndex outside 1..30: skip)
          ├─ active journey: answerToday(allFiveTrue) if day is today
          └─ any first error is rethrown to Prayer page; page catches and debugPrints
```

### G. Load/refresh errors and retry

```text
Repository stream error / write error
  └─ ChallengeCubit emits ChallengeError(message)
      └─ page renders status view with “حاول مرة أخرى”
          └─ retry() cancels subscriptions, resets active/records, emits Loading, re-listens
```

## 7. Feature dependencies

### جاهد نفسك (Journey)

- Journey is a separate feature under `lib/features/journey` with its own `Journey`, `BattleType`, `DayAnswer`, `JourneyRepository`, Firestore mapper/repository, cubit/scope, and UI.
- Home service grid has a “جاهد نفسك” item routing to `AppRoutes.journey` (Journey). There is also a separate home self-discipline card titled “جاهد نفسك” routing to `/music-challenge` (the separate music-detection page in the challenge folder). The 30-day challenge intro itself is titled “تحدي ٣٠ يوم” and is a different service-grid item.
- No direct Challenge ↔ Journey data sharing:
  - no shared Firestore collection or document,
  - no shared Dart entities, repositories, derivations, or local tables,
  - Challenge does not write Journey answers; Journey does not write Challenge tasks.
- The only connection is through `PrayerCommitmentSync.sync()` in the Prayer feature, which independently writes:
  - `ChallengeRepository.setTask(dayIndex, ChallengeTask.prayer, allFivePrayersDone)` for the active challenge, and
  - `JourneyRepository.answerToday(allFivePrayersDone)` for the active journey.
  Each side has its own data model and error isolation; failure in one does not block the other (the first error is rethrown after both attempts).
- Both features use Cloud Firestore per-user paths, Firebase Auth uid resolution via their own factories, `AppBootstrap.ready`, and similarly styled local presentation widgets (Challenge duplicates Journey-like visual constants rather than importing Journey widgets).

### مجاهد يتعلم روتيني (Intelligent Reminders)

- No integration with the 30-day Challenge.
- Routine feature stores its completion events in Drift `routine_events` for `adhkar`, `tasbih`, and `quran`, learns patterns in memory, and schedules local notifications.
- Challenge does not emit routine events; routine patterns/notifications do not read or write challenge task records.
- Task names overlap conceptually (`quran`, `azkar`) but are completely separate enums/models and have no shared completion criteria.
- The routine audit document is `docs/features/mujahid-routine.md`.

### Shared progress/completion systems

- Challenge is independent: no Drift table, no shared kubit/service, no shared SharedPreferences keys with Journey, Routine, Adhkar, Quran, Tasbih, or Prayer for challenge progress.
- Challenge uses Firebase Auth and Cloud Firestore's shared SDK/backend and relies on the shared app router/shell, but all challenge logic and persistence are feature-local.
- The only shared cross-feature write path is `PrayerCommitmentSync` (Prayer → Challenge + Journey), and it creates separate records in each repository.
- `firestore.rules` and `firestore.indexes.json` are shared project-level configuration but contain dedicated challenge paths/indexes.

### Other relevant features

- **Prayer (`features/prayer`)**: the only automatic producer of challenge task records. Local prayer log in `PrayerTracker` (`SharedPreferences`); only today's checkbox toggles trigger sync; all five prayers must be checked for the `prayer` task to be `true`; toggling any prayer to incomplete marks the task `false`.
- **Quran (`features/quran`)**: challenge `quran` task is manual only; reading, Quran wird, and routine Quran events do not update it.
- **Adhkar (`features/adhkar`)**: challenge `azkar` task is manual only; full adhkar session completion and routine events do not update it.
- **Good Deeds / Tasbih (`features/good_deeds`)**: challenge `goodDeed`/`personalJihad` tasks are manual only; no automatic updates.
- **Auth (`features/auth`)**: challenge slices data by Firebase Auth uid; sign-out resets cached repositories and unauthenticated access shows an error state.
- **Home (`features/home`)**: service grid entry to `/challenge`; separate self-discipline card entry to `/music-challenge`.
- **Settings / Notifications**: no Challenge settings or notification channel/IDs exist.

## 8. Issues and limitations

### Confirmed issues and limitations

1. **`ChallengeStatus.completed` is never persisted.**
   - `ChallengeStatus.completed` and Firestore status `'completed'` exist in the enum/mapper/rules/tests, but no repository method or cubit action writes it. Completion is only a client-derived state (`challengeIsComplete`).
   - The challenge document remains `status: active` after completion, so a completed run is still returned by `watchActiveChallenge` as active. The only persisted end state is `abandoned`, via manual end or starting another challenge.
   - A document manually/remotely set to `completed` would no longer match the active query and would appear as “not started”.

2. **Day 31 arrival completes the challenge regardless of task completion.**
   - `challengeIsComplete` returns true when `challengeDay31Arrived` is true (`elapsed >= 30`) even with zero task records. Tests explicitly assert “day 31 arrival alone completes an empty run”.
   - The completion page can therefore congratulate a user and show 0 completed days/0 tasks when they never completed any tasks (unless they ended the challenge earlier).

3. **Day 30 completion is reversible until day 31.**
   - At day 30 with 5/5 tasks, the state becomes `ChallengeCompleted`, but `canEditToday` is still true until elapsed reaches 30. Unchecking any day-30 task returns the state to `ChallengeInProgress`; the completion page then redirects back to Daily.

4. **No completion/status lifecycle automation or backend finalization.**
   - Status stays active; no server-side scheduler/finalizer exists. If a user never opens the app after day 30, Firestore has no completed document; derived completion only happens when the app computes it on read. There are no notifications when a challenge completes.

5. **Prayer-synced task records are written as `source: manual`, not `prayer_log`.**
   - `ChallengeTaskSource.prayerLog` and Firestore `prayer_log` mapping exist, but `ChallengeRepository.setTask` has no source argument and `FirestoreChallengeRepository.setTask` calls `taskRecordToData` with the default `source: manual`. `FakeChallengeRepository.setTask` also hardcodes `ChallengeTaskSource.manual`.
   - Thus the source metadata cannot distinguish manual toggles from prayer-log updates; the `TaskRecord` comment says prayer-log records may be written by “a future prayer integration”, while `PrayerCommitmentSync` already exists but does not set that source.

6. **Prayer sync is narrow and can overwrite manual state.**
   - It only runs from `PrayerPage._togglePrayerCheck` when the user toggles today's prayer checkbox. Starting a challenge or opening the app does not reconcile existing prayer logs, so a user who already checked all five prayers today and then starts the challenge sees the prayer task unchecked until another toggle.
   - It marks `prayer` true only when all five prayers are checked; unchecking any one prayer writes `done: false` (also overwriting a manually checked challenge task).
   - It only updates the `prayer` task; `quran`, `azkar`, `goodDeed`, and `personalJihad` have no automatic sync from their features.

7. **Date calculation inconsistency in prayer sync.**
   - `challenge_derived.dart` deliberately compares UTC calendar dates to avoid Duration/DST issues, while `PrayerCommitmentSync._dayIndex` uses local `targetDate.difference(startDate).inDays + 1`. Across DST transitions, a local-day difference can be 23/25 hours and `.inDays` can produce an off-by-one day index; the repository then rejects the write as non-current day.
   - Challenge day/start-date behavior also depends on device clock and timezone because `startDate` is derived from the stored instant in local time on read. Changing device date/timezone can shift displayed day and editability.

8. **Firebase initialization timing/auth recovery edge case.**
   - The router skips all redirects while `Firebase.apps.isEmpty`, and `ChallengeCubitScope` only subscribes to `authStateChanges` when `widget.uid == null`; `ChallengeCubitFactory.watchUid()` returns `Stream.value(null)` when `Firebase.apps.isEmpty`.
   - If a challenge page is entered before Firebase finishes initializing, `resolveUid()` returns null and the scope creates an unauthenticated cubit; the `Stream.value(null)` subscription emits only null and does not re-resolve a later signed-in uid. The page can remain on the error view until recreated/navigated again.
   - `FakeChallengeRepository` comment says “until the real persistence lands, the app itself”, which is stale because production uses `FirestoreChallengeRepository` once `Firebase.apps` is non-empty.

9. **No busy/disabled state or concurrency guard on user actions.**
   - Start, task toggle, and end buttons remain enabled while Firestore requests are pending; rapid taps can issue multiple writes. `startChallenge` creates a new challenge document each call and abandons the previous active one, so repeated taps could create/abandon multiple challenges.
   - The Firestore rules do not enforce a single active challenge invariant; `startChallenge` only updates the one newest active document returned by the query. Concurrent devices/writes can leave multiple active documents, and the active query picks the newest `startedAt`.

10. **No challenge history, delete, or direct repeat flow.**
    - Abandoned and previously completed challenge documents/records remain in Firestore, but the UI never lists old runs and there is no repository method used by the app to fetch them (only `watchTaskRecords(challengeId)` for a known ID).
    - Firestore rules have no `delete` permission; there is no cleanup or delete action.
    - From the completion screen there is no “start new challenge” action; the user must navigate to `/challenge`, end the completed run via “إنهاء التحدي”, then start again.

11. **No local persistence or Drift fallback for challenge data.**
    - Challenge is Firestore-only; `data/local` is a placeholder. Offline task toggles rely on the Firestore SDK's own queue/persistence (`persistenceEnabled: true`), not an application-level cache or outbox. If Firebase initialization/write fails, UI shows an error state (`ChallengeError`) with retry or keeps prior state on `StateError`; there is no local fallback challenge store.

12. **Task model is fixed and manual-only for most tasks.**
    - Five tasks and their Arabic labels are hardcoded in `ChallengeTask`/`kChallengeTasks`; no user customization, task descriptions, notes, or per-day reflections.
    - Only Prayer has an automatic bridge; Quran, Adhkar, Good Deeds, and Personal Jihad tasks must be toggled manually.
    - No reminders/notifications are sent for daily tasks or completion.

13. **No backfill or missed-day editing.**
    - Repository permits writes only for the current day and only before day 31; past days, missed days, and future days are read-only. This is confirmed by code checks and tests, and is a limitation for users who forget to mark a task.

14. **Malformed Firestore documents are silently dropped.**
    - `challengeFromData` returns null on malformed challenge fields, `taskRecordFromData` skips malformed task records, and unknown statuses cause the challenge to appear not started. There is no user-facing error or logging for corrupted/invalid documents; data can silently disappear from derived totals.

15. **Completion page has no overall percentage/overall progress and no end action.**
    - It shows fully completed days, total tasks done, and longest full streak only; overall percentage is available on Intro/Daily. Returning home is the only completion action; ending/restarting requires going through Intro.

16. **Tests do not cover the Firestore repository itself or the separate music screen.**
    - Tests cover derived logic, cubit with fake repository, mapper pure functions, pages with fake repository, and prayer sync. There is no emulator/integration test for `FirestoreChallengeRepository` stream/query/write behavior, no test for completion status persistence (because it is absent), and no widget/native tests for `MusicChallengePage`/`MusicDetectionPlatform`.

17. **Cross-feature/architecture coupling and duplication.**
    - `lib/features/prayer/data/prayer_commitment_sync.dart` imports `features/challenge/di` and `features/journey/di` and writes directly into both repositories; `ChallengeCubitFactory` imports auth's data layer (`AuthRepositoryImpl`, `FirebaseAuthDataSource`). This crosses feature boundaries relative to `ARCHITECTURE.md`'s feature-isolation guidance.
    - Challenge presentation duplicates Journey's visual constants/widgets locally rather than sharing them through `shared`; comments say it is intentional.
    - `data/use_cases`, `data/models`, `data/local`, and other `FOLDER_NOTE.txt` placeholders remain alongside implemented files.

18. **Stale/placeholder comments in source.**
    - `FakeChallengeRepository` describes itself as used by the app “until the real persistence lands”, although the factory uses Firestore when Firebase is initialized.
    - `TaskRecord` comments describe prayer-log writes as future, although `PrayerCommitmentSync` exists; actual source writing is still incomplete (see issue 5).

### Recommendations (not current behavior)

- Decide and implement an explicit persisted lifecycle: for example, write `status: completed` transactionally when completion conditions are met (or on an explicit finish action), and clarify whether day-31 arrival should complete an incomplete run. If auto-finalization is desired, add a server-side or deterministic client trigger and ensure rules allow the transition.
- Add a `source` parameter to `ChallengeRepository.setTask` (or a dedicated prayer-sync method) and pass `ChallengeTaskSource.prayerLog` from `PrayerCommitmentSync`; add tests asserting `prayer_log` is stored.
- Define prayer-task reconciliation semantics: avoid blind overwrites of manual state, document whether all-five-prayers is required, and reconcile on challenge start/app resume if desired.
- Add explicit busy/optimistic-lock handling to prevent duplicate start/toggle/end writes; consider transactions or a uniqueness check for the single-active-challenge invariant.
- Replace `PrayerCommitmentSync._dayIndex` with the same UTC calendar-date calculation used by `challengeElapsedDays`, and consider storing the local start date key separately if timezone changes must not shift day numbering.
- Make Firebase initialization state explicit before creating ChallengeCubitScope/repository (await bootstrap or re-resolve auth when Firebase becomes ready), and remove the stale fake-repository fallback comment.
- Improve completion/restart UX: add a clear start-new action on completion, expose challenge history if desired, and decide a retention/delete policy for abandoned/completed runs.
- Add local cache/offline UX beyond Firestore SDK defaults if the product requires reliable progress while Firebase is unavailable.
- Add tests for `FirestoreChallengeRepository` using the Firebase emulator (or a dedicated test harness), mapper round-trips through repository writes, lifecycle completion persistence, and prayer-sync source behavior. Add widget tests for the separate music page if it remains in this feature folder.
- Move cross-feature prayer sync into a shared/app-level integration service (or define clear shared contracts) to respect feature boundaries; centralize duplicated visual tokens if acceptable.
- Consider surfacing malformed document errors in logs/diagnostics instead of silently dropping them.
