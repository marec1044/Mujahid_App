# السبحة (Tasbih / Misbaha) — Technical Audit

Read-only technical audit of the Tasbih feature in the current Mujahid / Wird checkout. The user-facing feature is called **«السبحة»**; the implementation lives under `lib/features/good_deeds/` (the legacy folder and page names are `good_deeds` / `GoodDeedsPage`). There is no separate `features/tasbih` module.

The audit below documents only behavior present in the source code. Implemented behavior, confirmed issues, and absent functionality are called out separately.

---

## 1. Feature overview

### Purpose and user experience

The feature is a **custom, user-authored dhikr counter**. It does not load dhikr from the bundled Azkar database and does not present a preset library of azkar. The user:

1. writes or picks a dhikr phrase,
2. chooses a target repeat count,
3. counts repetitions by tapping the counter,
4. optionally saves the count to a local history log.

The feature has two presentation modes for the same counting session:

- **Bead mode** (`خرز` / `سبحة الخرز`) — a decorative curved bead strand (`TasbihBeadStrand`) above a circular tap ring (`TasbihProgressRing`). Tapping the ring increments the count; the bead strand itself is not wired to count.
- **Digital mode** (`رقمية` / `السبحة الرقمية`) — a hardware-style digital misbaha (`TasbihDigitalCounter`) with a custom-painted body, six-digit LCD and one large press button. Tapping the press button increments the count.

Both modes use the same controller and the same count value. Switching modes does not start a new session and does not reset the count.

### Entry point and route

- **Home screen tile**: `_ServicesGrid` in `lib/features/home/presentation/pages/home_page.dart` contains the tile `السبحة` with `Icons.toll_outlined`, routing to `AppRoutes.goodDeeds`.
- **Route**: `AppRoutes.goodDeeds` = `/good-deeds`, route name `good-deeds`, builder returns `const GoodDeedsPage()`. It is a top-level route in `appRoutes`, not a child route of Azkar or Settings.
- **Authentication gate**: the route itself declares no auth check. The global `appRouter.redirect` sends unauthenticated users to `/login` once `Firebase.apps` is non-empty; before Firebase is initialized the redirect is skipped. This is the same global behavior applied to all non-auth routes.
- **Back control**: the top bar's back button calls `context.go(AppRoutes.home)`, not a navigator pop. The page does not use `FeaturePageShell` or the app bottom navigation bar.

### Screens and states

The page is a single `StatefulWidget` whose body is selected by local state in `_buildBody`:

1. **Input / editing view** (`_editing == true` or no active dhikr)
2. **Counter view** (`_editing == false`, active dhikr, not completed)
3. **Completion view** (finite target reached)
4. **History bottom sheet** (modal)
5. **Confirmation dialogs** (reset, clear history)

#### 1. Input / editing view

Top bar:
- title `السبحة`,
- back button to home,
- **mode toggle** with tabs `خرز` and `رقمية` (tooltips `سبحة الخرز` and `السبحة الرقمية`),
- **history button** with tooltip `سجل التسبيحات`.

Main card:
- Heading `سبّح بذكرك` with subtitle `اكتب الذكر الذي تريده، واختر العدد، ثم ابدأ.`
- RTL multiline `TextField` (1–3 lines) with hint `مثال: سُبْحَانَ اللهِ وَبِحَمْدِهِ`. There is no length limit or text validation beyond trimming/requiring non-empty text.
- Seven hardcoded suggestion `ActionChip`s:
  - `سبحان الله`
  - `الحمد لله`
  - `الله أكبر`
  - `لا إله إلا الله`
  - `أستغفر الله`
  - `سبحان الله وبحمده`
  - `لا حول ولا قوة إلا بالله`
  
  Tapping a chip only fills the text field (it does not start counting).
- Target section `العدد المطلوب` with four mutually exclusive options from `CustomTasbihController.targets`: `٣٣ مرة` (default), `١٠٠ مرة`, `١٠٠٠ مرة`, and `بلا حدود` (unlimited, value `0`).
- Primary button `ابدأ التسبيح` (`WorshipPrimaryButton`), disabled while the trimmed input is empty.
- If a session already exists (the user came back via `تغيير الذكر`), a secondary button `إلغاء التعديل والعودة لذكرك` is shown. It returns to the current counter/completion state without resetting the count.

#### 2. Counter view

Common elements:
- label `ذكرك`,
- current dhikr text, RTL, font size automatically reduced by text length (`_dhikrFontSize`: 38 → 30 → 24 → 20 for longer lengths; compact mode for digital reduces by 20% and clamps to 18–30),
- target label: `٣٣ مرة` / `١٠٠ مرة` / `١٠٠٠ مرة` or `بلا حدود`,
- summary line:
  - finite target: `المجموع {count} من {target}` in Arabic-Indic digits,
  - unlimited: `المجموع {count} تسبيحة`.

Bead mode:
- `TasbihBeadStrand`: horizontally scrollable curved thread with beads; counted beads are tinted, the active bead is highlighted and a `+١` pulse floats up after each increment. The strand automatically centers the active bead with a 260 ms animation. It is visual only in this page: `onTap` is not passed, so tapping the strand does nothing.
- `TasbihProgressRing`: 200×200 circular counter with a gold progress arc, press scale animation (0.96), current count in Arabic-Indic digits, target label, and prompt `اضغط للعد`. Tapping the ring calls `_handleTap`. Both the ring and strand are composed with an 80 px vertical gap.

Digital mode:
- `TasbihDigitalCounter`: custom-painted handheld device (brown body, tan rim, cream LCD, large circular button), width capped at 330 px and proportional height from the reference aspect ratio. The LCD uses a seven-segment painter, always lights at least three digits, ghosts leading zeroes, and clamps the displayed number to `0..999999`. The press button has a 0.95 scale animation and tooltip `سبّح`.

Bottom action row (only when editing is false, a dhikr exists and it is not completed):
- `تصفير` — opens confirmation dialog `ابدأ من جديد؟` explaining that the current count will be zeroed while keeping the dhikr text; confirming calls `resetCount()`.
- `حفظ` — highlighted action; disabled when count is `0`; calls `_saveToHistory()`.
- `تغيير الذكر` — returns to the input view with the current dhikr and target prefilled.

Decorative fixed footer: `WorshipSkyline` and `WorshipOrnament`.

#### 3. Completion view

For a finite target, when count reaches the target the counter/body is replaced by the completion view:

- sparkle icon in a radial gold glow,
- title `تمّ ذكرك`,
- the dhikr text,
- large count `{target} من {target}` in Arabic-Indic digits,
- message `أتممت هذا العدد من ذكرك، تقبّل الله منك.`,
- a 650 ms fade/scale entrance animation (`TweenAnimationBuilder`),
- buttons:
  - `ابدأ من جديد` — calls `resetCount()` directly, with **no confirmation dialog**,
  - `حفظ في السجل` — calls `_saveToHistory()`,
  - `تغيير الذكر` — opens the input view with existing text/target.

There is no automatic history save and no automatic navigation on completion.

#### 4. History bottom sheet

Opened from the history icon via `showTasbihHistorySheet` (`showModalBottomSheet`, scroll-controlled, transparent background, 72% screen height).

- Header: `سجل التسبيحات`; subtitle shows `جارٍ التحميل...`, `لا توجد تسجيلات بعد`, or a pluralized count (`تسجيل واحد محفوظ`, `تسجيلان محفوظان`, etc.).
- Close button tooltip `إغلاق`.
- Loading spinner while `TasbihHistoryStore.load()` is pending.
- Empty state: icon + `لا توجد تسبيحات محفوظة بعد` + `اضغط «حفظ» بعد التسبيح ليظهر العدد هنا مع تاريخه.`
- List state: entries grouped under date headers from `arabicDateLabel` (`اليوم`, `أمس`, or Arabic weekday/day/month/year). Each tile shows:
  - dhikr text (RTL, max 2 lines with ellipsis),
  - time from `arabicTimeLabel` (12-hour Arabic-Indic time with `ص`/`م`),
  - count and target badge (`من ٣٣`, or `بلا حدود` when target `<= 0`).
- Clear action `مسح السجل` opens a confirmation dialog titled `مسح السجل؟` with message `سيتم حذف كل التسبيحات المحفوظة من هذا الجهاز.`; confirming removes the SharedPreferences key and empties the sheet list.
- There is no per-entry delete, edit, detail view, export, or search.

### Available settings and preferences

| Setting / preference | Where | Persisted? | Values / behavior |
|---|---|---|---|
| Counter presentation mode | Top bar toggle | Yes — SharedPreferences key `good_deeds.preferred_tasbih_style` | `beads` or `digital`; default `beads` |
| Target | Input screen chips | No | `33`, `100`, `1000`, or unlimited (`0`); resets to `33` on a new page |
| Dhikr text | Input field / suggestions | No | Any non-empty trimmed string; not saved across page instances |
| Active count | Controller memory | No | Lost when page state is disposed |
| Saved history | History sheet / save buttons | Yes — SharedPreferences key `good_deeds_tasbih_history_v1` | JSON list of saved snapshots, max 200 |
| Haptics | Built into interactions | No preference | Uses `flutter/services` `HapticFeedback`; no toggle |
| Sound / vibration mode | — | Not implemented | No audio or sound settings |
| Daily goal / reminders | — | Not implemented | No Tasbih notifications, goals, or streaks |

The mode toggle is available on every screen (input, counter, completion) and immediately writes the preference. The saved mode is loaded asynchronously in `initState`; `_styleChosenByUser` prevents a late load from overriding a toggle the user made before loading completed. The app's Settings page contains no Tasbih controls; the only Tasbih setting is this in-page style toggle.

---

## 2. Counting logic

### Single shared counting path

Both modes use the same `CustomTasbihController` and the same UI handler `_handleTap()`:

- Bead mode: `TasbihProgressRing.onTap` → `_handleTap()`.
- Digital mode: `TasbihDigitalCounter.onTap` (press button) → `_handleTap()`.
- The bead strand's own `onTap`/`enabled` parameters exist on the widget but are not passed by `GoodDeedsPage`; therefore the strand does not count.
- There is no separate counting logic, counter store, or target handling per mode. Mode selection only changes which widgets render.

### Starting a count

1. The user enters (or selects a suggestion into) the text field and selects a target chip.
2. `ابدأ التسبيح` is enabled only if `_dhikrInput.text.trim().isNotEmpty`.
3. `_start()`:
   - trims the text and returns if empty,
   - unfocuses the field,
   - calls `_controller.start(text, target: _selectedTarget)`,
   - sets `_routineEventRecorded = false`,
   - sets `_editing = false`,
   - triggers `HapticFeedback.lightImpact()`.
4. `CustomTasbihController.start()`:
   - trims again; returns if empty,
   - sets `_dhikr`,
   - updates `_target` only if the supplied target is one of `[33, 100, 1000, 0]`; otherwise the previous target remains,
   - resets `_count = 0`,
   - creates `_sessionId = 'tasbih:${DateTime.now().microsecondsSinceEpoch}'`,
   - sets `_startedAt = DateTime.now()`,
   - calls `notifyListeners()`.

The controller keeps `_startedAt` and `_sessionId` in memory; neither is shown in the UI. `startedAt` is not persisted to history or routine events; only the history save time is stored.

### Incrementing and completion

- `_handleTap()` returns early if `!_controller.hasDhikr` or `_controller.isCompleted`.
- It calls `_controller.tap()` and switches on `CustomTasbihTapResult`:
  - `counted` → `HapticFeedback.selectionClick()`,
  - `completed` → `HapticFeedback.mediumImpact()` and `_recordRoutineEvent()`,
  - `ignored` → nothing.
- `CustomTasbihController.tap()`:
  - returns `ignored` if no dhikr or already completed,
  - increments `_count` by exactly 1,
  - for a finite target, `completed = !isUnlimited && _count >= _target`,
  - calls `notifyListeners()`,
  - returns `completed` or `counted`.
- `isCompleted` is `hasDhikr && !isUnlimited && _count >= _target`.
- `progress` is `0` for unlimited, otherwise `(count / target).clamp(0.0, 1.0)`.
- On a finite target, tapping the final repetition makes `isCompleted` true; the page's `AnimatedBuilder` rebuilds and `_buildBody` switches from the counter view to the completion view. Further `tap()` calls are ignored, and the counter widgets are no longer rendered.
- On an unlimited target, `isUnlimited` is true, `isCompleted` is always false, `progress` is always 0, and counting never transitions to the completion view. The bead strand grows its bead count as `max(count + 21, 33)`, and the digital LCD clamps its visual display at `999999` while the Dart integer count continues increasing.
- The completion view has no upper limit check beyond the controller; reaching the target is the only completion condition. There is no sound, vibration pattern beyond the haptic call, automatic save, or automatic route transition.

### Reset behavior

There are two reset paths:

1. **Counter `تصفير`** — opens the confirmation dialog. On confirmation, calls `_controller.resetCount()` and `HapticFeedback.lightImpact()`. `resetCount()` returns if count is already 0; otherwise sets `_count = 0` and notifies. It keeps the dhikr, target, `_sessionId`, and `_startedAt`.
2. **Completion `ابدأ من جديد`** — calls `_controller.resetCount()` directly without a dialog. Because the previous view was completion, resetting returns to the counter view with the same dhikr/target and zero count.

Important side effect: `resetCount()` does **not** clear `_routineEventRecorded` in the page, and does not generate a new `_sessionId`. See the routine-event issue in Section 8.

### Editing and starting over

- `تغيير الذكر` calls `_edit()`: copies the current dhikr into the text field, sets `_selectedTarget = _controller.target`, and sets `_editing = true`.
- `إلغاء التعديل والعودة لذكرك` calls `_cancelEdit()` and simply sets `_editing = false`, preserving the active controller state/count.
- Pressing `ابدأ التسبيح` in the editing view calls `start()`, which always resets count to 0 and generates a new session ID, even if the user is editing an already in-progress session. There is no confirmation or warning for losing the unsaved count.
- `_routineEventRecorded` is reset to false only in `_start()`.

### Sessions and historical counts

- A "session" exists only as `_sessionId` + `_startedAt` inside the `CustomTasbihController` in memory. There is no persisted session table or session list.
- The **history** is not a session log in the technical sense; it stores manual snapshots created by `حفظ` / `حفظ في السجل`. An entry contains:
  - `dhikr` (trimmed string),
  - `target` (int; `0` means unlimited),
  - `count` (int snapshot at save time),
  - `savedAt` (timestamp at save time).
- Saving does not end or lock the session. The user can keep counting after saving in the counter view, or save again from the completion view. Nothing prevents multiple saved entries for the same session/count.
- Unlimited sessions can be saved at any positive count.
- Saved entries are grouped by save date in the history sheet; there is no per-day total, streak, statistics, or automatic history entry on completion.
- The history list is capped at **200 entries**; when adding a new entry, `TasbihHistoryStore.add` prepends the new entry, loads/sorts existing entries, and removes entries beyond 200.

### Targets and limits

| Target | Behavior |
|---|---|
| `33` (default) | Counts from 0 to 33; reaches completion at 33 and stops. |
| `100` | Counts from 0 to 100; reaches completion at 100 and stops. |
| `1000` | Counts from 0 to 1000; bead mode builds a 1000-item lazy horizontal strand; reaches completion at 1000 and stops. |
| `0` (`بلا حدود`) | Never completes; no target limit; persists only if manually saved. |

The controller also supports `clear()` (clears dhikr, count, target back to 33, session ID, startedAt), but no production UI calls `clear()`; only unit tests exercise it. In the page, returning to the writing screen happens on initial state or via editing; there is no explicit "clear dhikr" button.

### Closing the app or restarting

- **Active count, current dhikr, selected target, editing/counter/completion state, session ID, and start time are all in-memory only.** They live in `_GoodDeedsPageState` and its `CustomTasbihController`. Disposing the page or terminating the app loses them.
- On reopening `/good-deeds`, a new `CustomTasbihController` is created and the page starts in the input view with an empty field and default target 33. The widget test `leaving and reopening starts a fresh in-memory session` confirms this for the page.
- **Persisted across app restarts**:
  - the chosen presentation style in SharedPreferences,
  - manually saved history entries in SharedPreferences,
  - routine completion events in the local Drift database (when a record call succeeded).
- Merely backgrounding the app does not itself clear memory if the OS retains the process, but the feature offers no lifecycle restoration or persistence for an in-progress count. If the process is killed, the count is gone.

---

## 3. Technical architecture

### Layers and organization

The feature directory is `lib/features/good_deeds/`, but only `presentation/` contains implementation code. `data/` and `domain/` contain only `FOLDER_NOTE.txt` placeholders:

- `lib/features/good_deeds/data/models/FOLDER_NOTE.txt`
- `lib/features/good_deeds/data/repositories/FOLDER_NOTE.txt`
- `lib/features/good_deeds/data/remote/FOLDER_NOTE.txt`
- `lib/features/good_deeds/domain/repositories/FOLDER_NOTE.txt`
- `lib/features/good_deeds/domain/use_cases/FOLDER_NOTE.txt`
- `assets/images/features/good_deeds/FOLDER_NOTE.txt` (folder is listed in `pubspec.yaml` assets, but no Dart code references an image from it)

### UI components and screens

- **`GoodDeedsPage`** (`lib/features/good_deeds/presentation/pages/good_deeds_page.dart`) — the single screen and state owner for input, counter, completion, dialogs, style toggle, action footer, save snackbar, and routine-event emission.
- **`TasbihBeadStrand`** — stateful decorative bead-strand widget with scroll controller, pulse animation controller, custom thread painter and bead widget.
- **`TasbihProgressRing`** — stateful circular tap target with progress arc painter, press animation, count display, completed icon branch and semantics.
- **`TasbihDigitalCounter`** — stateless custom-painted digital device; contains private `_DevicePainter`, `_LcdPanel`, `_SevenSegmentNumber`, `_SevenSegmentPainter`, `_PressButton`.
- **`TasbihHistorySheet`** + `showTasbihHistorySheet` — modal bottom sheet with its own load state, history list, date headers, tiles, empty state, and clear confirmation. Private widgets: `_HistoryList`, `_DateHeader`, `_HistoryTile`, `_EmptyHistory`.
- Private page widgets: `_HistoryButton`, `_CounterAction`, `_SibhaStyleToggle`, `_StyleTab`, `_TargetChip`. Dialog UI is built inline with `showDialog`.

### Navigation and routes

- Route constant: `AppRoutes.goodDeeds = '/good-deeds'`.
- Router registration: `GoRoute(path: AppRoutes.goodDeeds, name: 'good-deeds', builder: (context, state) => const GoodDeedsPage())`.
- Entry: Home `_ServicesGrid` tile `السبحة` → `AppRoutes.goodDeeds` via callback.
- No route parameters, no named sub-routes, no deep-link arguments.
- Top-bar back uses `context.go(AppRoutes.home)`.
- The page is not wrapped in `FeaturePageShell`; no bottom navigation is displayed.
- The route is subject to the global GoRouter auth redirect described in Section 1.

### State management

- **Flutter built-in state**: `GoodDeedsPage` is a `StatefulWidget`; local fields (`_editing`, `_selectedTarget`, `_style`, `_styleChosenByUser`, `_routineEventRecorded`) use `setState`.
- **Counter state**: `CustomTasbihController extends ChangeNotifier`; the page listens with `AnimatedBuilder(animation: _controller)` and calls controller methods on interactions.
- **History sheet state**: local `List<TasbihHistoryEntry>? _entries` loaded asynchronously in `initState`, updated with `setState` after load/clear.
- **No app-wide state package** (no Provider/Riverpod/Bloc/GetX) is used by this feature. `shared_preferences` is read directly in the page for the style; `TasbihHistoryStore` wraps SharedPreferences for history.
- Controller lifecycle: created in `GoodDeedsPage.initState`, disposed in `dispose`; `_dhikrInput` TextEditingController is also disposed.
- The history sheet is created fresh on each open; it loads entries once and does not subscribe to changes made while it is closed (the sheet blocks interaction with the page while open).

### Controllers and business logic

- **`CustomTasbihController`** owns:
  - `_dhikr`, `_target`, `_count`, `_sessionId`, `_startedAt`,
  - allowed targets `[33, 100, 1000, 0]`,
  - `start()`, `tap()`, `resetCount()`, `clear()`,
  - derived values `hasDhikr`, `isUnlimited`, `isCompleted`, `progress`.
- **Counting rule** lives in `tap()` and derived getters.
- **Page-level business logic** (`_GoodDeedsPageState`) handles:
  - target selection/UI validation (`canStart`),
  - mode persistence/load,
  - save-to-history snapshotting + snackbar + haptic,
  - auto-recording a routine event on completion or manual save,
  - reset dialog, editing flow, completion UI, auto font size.
- **`TasbihHistoryStore`** handles JSON serialization, validation on read, sorting, capping at 200, SharedPreferences read/write/clear, and error swallowing/logging.
- **Routine event recording** is delegated through `RecordRoutineCompletion.tasbihSession` to `DriftRoutineEventRepository`.

### Models

- `CustomTasbihTapResult` — enum `{ counted, completed, ignored }`.
- `_SibhaStyle` — private page enum `{ beads, digital }`.
- `TasbihHistoryEntry` — immutable history model with `dhikr`, `target`, `count`, `savedAt`; `isUnlimited`; `toJson()` / `fromJson()`.
- `RoutineCompletionEvent` (shared intelligent-reminders entity) — `id`, `activityType`, `activityKey`, `occurredAt`, `durationSeconds?`, `count?`.
- `RoutineActivityType` — shared enum includes `tasbih` alongside `adhkar` and `quran`.
- No dedicated persisted Tasbih session/controller model exists beyond the in-memory controller fields and the history entry model.

### Services and repositories

- **`TasbihHistoryStore`** — local repository-like store for saved counts; not an abstract interface. Constructor accepts `bool persist = true` (available to disable persistence for callers/tests; current tests use the default). The history sheet accepts an optional injected `TasbihHistoryStore? store`; the page uses `TasbihHistoryStore()` directly on each save.
- **`RecordRoutineCompletion`** — shared use case in `intelligent_reminders`; `tasbihSession(sessionId:, occurredAt:, count:)` constructs a `RoutineCompletionEvent` with `activityType: RoutineActivityType.tasbih`, `activityKey: 'tasbih'`, and records it through a `RoutineEventRepository`.
- **`RoutineEventRepository`** — interface with `record`, `load`, `purgeBefore`.
- **`DriftRoutineEventRepository`** — Drift implementation using `AppDatabase.instance`.
- **`TasbihHistoryStore` is the only storage service specific to this feature.** There is no separate Tasbih service, database repository, sync service, audio service, or notification service.

### Drift database integration

The feature itself does not import Drift. Its only database interaction is indirect through routine completion:

`GoodDeedsPage._recordRoutineEvent()` → `RecordRoutineCompletion.tasbihSession(...)` → `DriftRoutineEventRepository.record(...)` → `AppDatabase.instance.routineEvents` (`RoutineEvents` table in `mujahid.sqlite`).

Details are in Section 4.

### Backend / API integration

- **None for Tasbih.** No Firestore, HTTP client, Firebase call, remote API, or cloud sync is used in any Tasbih-specific file.
- Firebase exists in the app globally for authentication and affects route access through the global router redirect; Tasbih does not call Firebase.
- All persistence is local (SharedPreferences and, indirectly, local SQLite via Drift).

---

## 4. Database and persistence

### Is counting persisted?

**No — active counting is not persisted.** Current count, current dhikr, target, session state, session ID, start time, and last selected mode-in-progress are not written to any database or preference. Only three things are persisted:

1. preferred presentation style (SharedPreferences),
2. manually saved history snapshots (SharedPreferences),
3. routine completion events written indirectly to Drift.

There is no Drift table for Tasbih counts or Tasbih history.

### SharedPreferences persistence

#### Preferred style

- Key: `good_deeds.preferred_tasbih_style`
- Writer: `_setStyle` on toggle tap (`'digital'` or `'beads'`).
- Reader: `_loadPreferredStyle` in `initState`.
- Any value other than `'digital'` loads as `beads`.
- Loading is asynchronous; the default render is beads until the preference resolves unless the user has already toggled.

#### Saved history

- Key: `good_deeds_tasbih_history_v1`
- Type: JSON-encoded List stored as a single String.
- Entry JSON shape:

```json
{
  "dhikr": "أستغفر الله",
  "target": 33,
  "count": 12,
  "savedAt": "2026-12-07T09:05:00.000"
}
```

- `TasbihHistoryEntry.fromJson` validation:
  - raw value must be a `Map`,
  - `dhikr` must be a non-empty String (trimmed),
  - `target` and `count` must be `int` and `count >= 0`,
  - `savedAt` is parsed if it is a String; if missing, not a String, or unparseable it falls back to `DateTime.now()`,
  - malformed entries in an otherwise valid list are skipped.
- `TasbihHistoryStore.load()`:
  - returns `[]` if persistence disabled, no value, empty value, non-list JSON, or on `FormatException`,
  - parses and filters entries, then sorts newest-first by `savedAt`,
  - catches other errors and `debugPrint`s them, returning `[]`.
- `TasbihHistoryStore.add(entry)`:
  - loads existing entries via `load()`,
  - prepends the new entry,
  - trims to `maxEntries = 200` by removing the tail,
  - calls `_persist` which writes `jsonEncode` to SharedPreferences,
  - returns the updated list.
- `TasbihHistoryStore.clear()`:
  - removes the SharedPreferences key; catches/logs errors.
- Error handling: `_persist` catches all errors and only calls `debugPrint`; `add()` still returns the updated list. The page does not check whether persistence succeeded and still shows the success snackbar `حُفظ {count} تسبيحة في السجل`.

### How current counts and historical records are stored

| Data | Storage | Read / write path | Retention |
|---|---|---|---|
| Active count | Dart memory (`CustomTasbihController._count`) | `GoodDeedsPage` → controller | Until page disposed or process killed |
| Active dhikr / target | Dart memory (controller + page field) | `GoodDeedsPage` | Same |
| Session ID / start time | Dart memory | Controller `start()` | Same; not used by history |
| Preferred mode | SharedPreferences `good_deeds.preferred_tasbih_style` | `_loadPreferredStyle` / `_setStyle` | Persistent |
| Saved history snapshots | SharedPreferences `good_deeds_tasbih_history_v1` | `TasbihHistoryStore.load/add/clear` | Persistent, newest 200 |
| Routine events | Drift SQLite table `RoutineEvents` | `RecordRoutineCompletion` → `DriftRoutineEventRepository` | Persistent local rows |

History is retrieved only when the history sheet opens (or when `add`/`load` is invoked). There is no reactive stream or listener updating the page/history sheet from storage.

### Routine events in Drift

- Database: `AppDatabase` (`lib/core/database/app_database.dart`), local file `<applicationDocumentsDirectory>/mujahid.sqlite` opened lazily with `NativeDatabase.createInBackground`.
- Schema version: `4`.
- Migration: when upgrading from `< 4`, `m.createTable(routineEvents)` is called.
- Table definition (`lib/core/database/tables/routine_events_table.dart`):

| Column | Type | Constraints |
|---|---|---|
| `id` | text | primary key |
| `activityType` | text | not null, stored as enum `.name` (`'tasbih'`) |
| `activityKey` | text | not null, `'tasbih'` for all Tasbih sessions |
| `occurredAt` | dateTime | not null |
| `durationSeconds` | integer | nullable; `null` for Tasbih |
| `count` | integer | nullable; the count passed when recording |

- `DriftRoutineEventRepository.record` uses `insertOnConflictUpdate` keyed by `id`.
- Tasbih event identity: `id = controller.sessionId` (`tasbih:<microsecondsSinceEpoch>`), `activityType = RoutineActivityType.tasbih`, `activityKey = 'tasbih'`, `occurredAt = DateTime.now()`, `durationSeconds = null`, `count = controller.count`.
- `RoutineCompletionEvent` mapping in `RecordRoutineCompletion.tasbihSession`.
- The Tasbih page does not load or display these events. The intelligent-reminders feature later loads events via `DriftRoutineEventRepository.load()` and learns patterns (`LearnRoutinePatterns` groups by activity type, then by `activityKey`, so all Tasbih events share the `'tasbih'` key; `durationSeconds` is not used for Tasbih; `count` is carried on the entity but the learner bases patterns on event times).
- There is no purge call wired into the Tasbih feature; `purgeBefore` exists on the repository interface/implementation but is not invoked from Tasbih.

### Do the two counting modes share a data model?

**Yes.** Both modes use the exact same `CustomTasbihController`, target values, count, session ID, and history entry shape. The only distinction is UI rendering:
- bead mode renders `TasbihBeadStrand` + `TasbihProgressRing`,
- digital mode renders `TasbihDigitalCounter`.

The persisted history does not record which UI mode was active. The persisted presentation style applies globally to the page regardless of the entry.

### How resets and updates affect stored data

- `تصفير` / `ابدأ من جديد`: resets only the in-memory `_count`; does not touch history, style preference, or routine events.
- `تغيير الذكر` then `ابدأ التسبيح`: replaces in-memory dhikr/target/count/session; does not and cannot edit prior saved history entries. It resets `_routineEventRecorded` to false.
- Manual `حفظ` / `حفظ في السجل`: appends a snapshot to SharedPreferences; also may trigger one routine event if the page-level flag is still false.
- `مسح السجل`: removes only the SharedPreferences history key; does not delete routine events from Drift and does not affect the current counter.
- Reaching completion: records a routine event (subject to the flag caveat) but does not save history.

---

## 5. File responsibility map

| File | Responsibility | Connection to Tasbih |
|---|---|---|
| `lib/features/good_deeds/presentation/pages/good_deeds_page.dart` | Main screen/state: input, counter, completion, mode toggle, save/reset/edit, history sheet trigger, routine event emission | Primary Tasbih UI and business flow |
| `lib/features/good_deeds/presentation/state/custom_tasbih_controller.dart` | In-memory session controller: dhikr, target, count, sessionId, startedAt, start/tap/reset/clear, completion/progress getters | Core counting logic used by both modes |
| `lib/features/good_deeds/presentation/state/tasbih_history_store.dart` | `TasbihHistoryEntry` model and `TasbihHistoryStore` SharedPreferences persistence (key `good_deeds_tasbih_history_v1`, max 200) | Saved history storage |
| `lib/features/good_deeds/presentation/widgets/tasbih_bead_strand.dart` | Decorative curved bead thread, counted/active beads, pulse animation, auto-centering; exposes unused `onTap`/`enabled` API | Bead-mode visual counter (not tap target in page) |
| `lib/features/good_deeds/presentation/widgets/tasbih_progress_ring.dart` | Circular progress ring and tap target, Arabic count display, press/completion visuals | Bead-mode counting target |
| `lib/features/good_deeds/presentation/widgets/tasbih_digital_counter.dart` | Custom-painted digital misbaha device, seven-segment LCD, press button | Digital-mode counting UI |
| `lib/features/good_deeds/presentation/widgets/tasbih_history_sheet.dart` | History modal sheet, date grouping, entry tiles, empty/loading states, clear confirmation | Displays/clears saved history |
| `lib/app/router/app_routes.dart` | Declares `goodDeeds = '/good-deeds'` | Route constant |
| `lib/app/router/app_router.dart` | Registers `/good-deeds` → `GoodDeedsPage`; global auth redirect | Navigation entry |
| `lib/features/home/presentation/pages/home_page.dart` | Home services grid tile `السبحة` routing to `/good-deeds` | Main entry point |
| `lib/shared/theme/worship_palette.dart` | Shared worship palette used by page/widgets/dialogs/history | Visual theme |
| `lib/shared/widgets/worship_background.dart` | Shared gradient page background | Page shell visuals |
| `lib/shared/widgets/worship_top_bar.dart` | Shared top bar with title/back/trailing | Page top bar |
| `lib/shared/widgets/worship_buttons.dart` | `WorshipPrimaryButton`, `WorshipOutlineButton` | Input/completion action buttons |
| `lib/shared/widgets/worship_ornament.dart` | Decorative ornament footer | Page footer |
| `lib/shared/widgets/worship_skyline.dart` | Mosque skyline footer | Page footer |
| `lib/shared/utils/arabic_digits.dart` | Converts numbers to Arabic-Indic digits; used in counters, labels, snackbar, sheet | Formatting |
| `lib/shared/utils/arabic_date.dart` | `arabicDateLabel` and `arabicTimeLabel` for history grouping/time | History sheet formatting |
| `lib/features/intelligent_reminders/domain/use_cases/record_routine_completion.dart` | Shared use case with `tasbihSession(...)` | Indirect Drift event write |
| `lib/features/intelligent_reminders/domain/entities/routine_activity_type.dart` | Enum with `tasbih` value | Event type discriminator |
| `lib/features/intelligent_reminders/domain/entities/routine_completion_event.dart` | Shared routine event model with `count` | Drift event payload |
| `lib/features/intelligent_reminders/domain/repositories/routine_event_repository.dart` | Repository contract (`record`, `load`, `purgeBefore`) | Event persistence abstraction |
| `lib/features/intelligent_reminders/data/repositories/drift_routine_event_repository.dart` | Drift implementation using `insertOnConflictUpdate` | Writes/reads `RoutineEvents` |
| `lib/core/database/tables/routine_events_table.dart` | Defines `RoutineEvents` columns | Drift table receiving Tasbih events |
| `lib/core/database/app_database.dart` | `AppDatabase`, schema v4, migration creates `routineEvents`; generated `app_database.g.dart` | Local SQLite integration |
| `lib/core/notifications/routine_notification_scheduler.dart` | Maps `RoutineActivityType.tasbih` to notification copy `وقت التسبيح` / `تحب تكمل تسبيحتك المعتادة؟` | Downstream consumer of Tasbih routine events |
| `lib/features/intelligent_reminders/presentation/pages/intelligent_reminders_info_page.dart` | Displays `المسبحة` routine status/label and explanatory text mentioning المسبحة | Downstream consumer |
| `lib/features/intelligent_reminders/domain/use_cases/get_routine_patterns.dart` | Loads routine events and runs learner | Downstream consumer |
| `lib/features/intelligent_reminders/domain/use_cases/learn_routine_patterns.dart` | Learns patterns per activity type/key from events | Downstream consumer |
| `pubspec.yaml` | Declares `shared_preferences`, `go_router`, `drift`, fonts (`Cairo`), and empty `assets/images/features/good_deeds/` asset folder | Dependencies/font/asset declaration |
| `test/features/good_deeds/custom_tasbih_controller_test.dart` | 6 unit tests for controller start/tap/reset/clear/unlimited/no-persistence | Test coverage |
| `test/features/good_deeds/tasbih_history_store_test.dart` | 5 tests for save/sort/unlimited/clear/corruption/malformed entries | Test coverage |
| `test/features/good_deeds/good_deeds_page_test.dart` | 13 widget tests for route input, suggestions, counting, targets, unlimited, history, completion, reopening, edit, ring-only tapping, style toggle/persistence | Test coverage |
| `lib/features/good_deeds/data/**/FOLDER_NOTE.txt`, `domain/**/FOLDER_NOTE.txt` | Placeholder notes only; reserved layers, no implementation | No runtime responsibility |
| `assets/images/features/good_deeds/FOLDER_NOTE.txt` | Empty asset folder note | Listed in pubspec but unused by code |

---

## 6. Data flow

### 6.1 Start a counting session

```text
User enters dhikr / taps suggestion / picks target
  → TextField onChanged (setState) / ActionChip sets controller text (setState) / _TargetChip sets _selectedTarget (setState)
  → UI enables ابدأ التسبيح when trimmed text is non-empty
  → User taps ابدأ التسبيح
  → _start()
      → _controller.start(text, target: _selectedTarget)
          → trims, validates target, resets count, creates sessionId + startedAt, notifyListeners()
      → _routineEventRecorded = false
      → _editing = false
      → HapticFeedback.lightImpact()
  → AnimatedBuilder rebuilds
  → _buildBody selects counter view (bead strand + ring, or digital counter according to _style)
```

No persistence occurs in this flow.

### 6.2 User tap → count increment → UI refresh

Required path for the main counting interaction:

```text
User Tap
  → UI event:
      bead mode: TasbihProgressRing.onTap → _handleTap()
      digital mode: TasbihDigitalCounter press button onTap → _handleTap()
  → _handleTap() checks hasDhikr and !isCompleted
  → Counting logic:
      CustomTasbihController.tap()
        → rejects if no dhikr / completed
        → _count++
        → computes completed = finite && count >= target
        → notifyListeners()
        → returns counted | completed | ignored
  → State update: ChangeNotifier notifies AnimatedBuilder
  → Persistence: none for the count itself
  → UI refresh:
      page rebuilds via AnimatedBuilder
      bead mode: TasbihBeadStrand.didUpdateWidget sees count change
                   → pulses +١, animates recenter
                 TasbihProgressRing rebuilds arc + count text
      digital mode: TasbihDigitalCounter rebuilds LCD seven-segment text
      summary line updates المجموع ...
      Haptic: selectionClick on counted, mediumImpact on completed
  → If completed:
      _recordRoutineEvent() fires (once per page session flag)
      next rebuild selects completion view instead of counter
```

### 6.3 Completion and routine event path

```text
Count reaches finite target
  → CustomTasbihController.tap() returns completed
  → _handleTap():
      → HapticFeedback.mediumImpact()
      → _recordRoutineEvent()
          → guard: if _routineEventRecorded || !hasDhikr → return
          → _routineEventRecorded = true
          → RecordRoutineCompletion.tasbihSession(
                sessionId: controller.sessionId,
                occurredAt: DateTime.now(),
                count: controller.count)
              → DriftRoutineEventRepository.record(...)
                  → AppDatabase.instance.routineEvents insertOnConflictUpdate(
                        id: sessionId,
                        activityType: 'tasbih',
                        activityKey: 'tasbih',
                        occurredAt: now,
                        durationSeconds: null,
                        count: count)
  → Page rebuild switches _buildBody to completion view
  → Completion view renders animation, dhikr, count/target, actions
```

The `_routineRecorder.tasbihSession(...)` future is not awaited and has no `.catchError`/try-catch in the page. The Drift write happens asynchronously in the background. No notifications or UI are refreshed by this flow inside the Tasbih feature.

### 6.4 Manual save to history

```text
User taps حفظ (counter) or حفظ في السجل (completion)
  → _saveToHistory()
      → ignores if no dhikr or count == 0
      → snapshots count = controller.count
      → _recordRoutineEvent()  [may write routine event if flag still false]
      → TasbihHistoryStore().add(TasbihHistoryEntry(
            dhikr: controller.dhikr,
            target: controller.target,
            count: count,
            savedAt: DateTime.now()))
          → load() reads SharedPreferences key good_deeds_tasbih_history_v1
                   decodes JSON, filters malformed entries, sorts by savedAt desc
          → prepend new entry
          → trim to max 200
          → _persist() jsonEncode and setString(...)
              [errors are caught and debugPrint-ed, not surfaced]
      → if mounted:
          → HapticFeedback.mediumImpact()
          → SnackBar: حُفظ {count} تسبيحة في السجل
  → UI refresh: only the snackbar; counter value and screen stay unchanged
  → History sheet, when later opened, calls store.load() again and displays entry
```

The routine event is not necessarily associated with the history snapshot: for a finite session without prior manual save, completion records the target count; if a manual save happened earlier, the first save already consumed the page's one-shot routine-event flag.

### 6.5 Open / clear history

```text
User taps history icon
  → showTasbihHistorySheet(context)
  → TasbihHistorySheet.initState → _load()
      → _store.load()
      → if mounted setState(_entries = entries)
  → UI shows spinner → empty state or date-grouped list

User taps مسح السجل
  → _clear() shows AlertDialog
  → confirm → store.clear() removes SharedPreferences key
  → setState(_entries = const [])
  → sheet shows empty state
```

### 6.6 Reset / edit flow

```text
Counter: user taps تصفير
  → _confirmReset() shows dialog
  → confirm → controller.resetCount()
      → if count == 0 return; else count = 0, notifyListeners()
  → HapticFeedback.lightImpact()
  → AnimatedBuilder rebuilds counter at 0 (dhikr/target/session unchanged)

Completion: user taps ابدأ من جديد
  → controller.resetCount() directly (no dialog)
  → AnimatedBuilder rebuilds counter at 0

User taps تغيير الذكر
  → _edit(): copies current dhikr into TextEditingController, sets _selectedTarget = controller.target, _editing = true
  → input view shows cancel button if controller.hasDhikr

User taps ابدأ التسبيح in edit view
  → _start() starts a fresh session (count reset to 0, new session ID, routine flag false)
```

---

## 7. Dependencies and shared architecture

### Packages used by the feature

From `pubspec.yaml` / imports:

- `flutter` (`material.dart`, `services.dart`) — UI, haptics, text input.
- `shared_preferences` — style and history persistence.
- `go_router` — route navigation (`context.go`).
- `flutter/foundation.dart` — `ChangeNotifier` and `debugPrint` in controller/store.
- `dart:convert` — history JSON encoding/decoding.
- `dart:math` — geometry/math in bead strand, progress ring, digital counter.
- Indirectly via intelligent-reminders: `drift`, `path_provider`, `sqlite3` (app database), all only for routine events.

No image, audio, animation package, state management package, or backend SDK is imported by Tasbih-specific files. Animations use built-in `AnimationController`, `TweenAnimationBuilder`, `AnimatedContainer`, `AnimatedScale`, `AnimatedSwitcher`, and custom painters.

### Shared UI and utilities

The Tasbih page reuses the shared worship visual system also used by Azkar:

- `WorshipPalette` (`lib/shared/theme/worship_palette.dart`) — light/dark palette used by page and all Tasbih widgets/dialogs/sheet.
- `WorshipBackground`, `WorshipTopBar`, `WorshipPrimaryButton`, `WorshipOutlineButton`, `WorshipOrnament`, `WorshipSkyline` — shared page chrome.
- `arabicDigits`, `arabicDateLabel`, `arabicTimeLabel` — numeric/date/time formatting.
- `Cairo` font family declared in `pubspec.yaml` and referenced directly by widget text styles.

The digital device's colors are hardcoded constants in `TasbihDigitalCounter` rather than taken from `WorshipPalette`, so that one widget does not follow light/dark palette changes; the rest of the feature uses the palette.

### Shared database and routine architecture

- `RecordRoutineCompletion` is the shared use case also used by Adhkar and Quran wird features. Tasbih's call is `tasbihSession`.
- `RoutineCompletionEvent`, `RoutineEventRepository`, `DriftRoutineEventRepository`, `RoutineEvents` table, and `AppDatabase` form the shared local persistence infrastructure.
- The intelligent-reminders feature owns the downstream learning/notification pipeline. It includes `tasbih` in `RoutineActivityType`, shows `المسبحة` in its UI, and has Tasbih notification copy `وقت التسبيح` / `تحب تكمل تسبيحتك المعتادة؟`.
- The Tasbih page has no direct dependency on notification scheduling; it only writes events. It does not call `RefreshRoutineReminders` or otherwise trigger immediate recomputation after a session.

### Relationship to Azkar

- Tasbih is separate from the Azkar feature (`lib/features/adhkar/`).
- It does not read `assets/data/adhkar.json`, the Drift `adhkar` table, Azkar categories, or Azkar completion state. Its dhikr is user-entered or chosen from its own hardcoded seven-item suggestion list.
- The two features share the worship palette/background/top bar/decorative widgets and the routine-completion pipeline, but not content or counters.

### Unused or placeholder infrastructure

- `lib/features/good_deeds/data/` and `domain/` contain only folder notes; no data/domain layer exists.
- `assets/images/features/good_deeds/` contains only a note; no image from it is referenced.
- `CustomTasbihController.clear()` is only referenced by unit tests, not production UI.
- `TasbihBeadStrand.onTap` and `TasbihBeadStrand.enabled` are not supplied by the page.
- `TasbihProgressRing.completed` is supplied with `_controller.isCompleted`, but the counter view is only rendered when `!_controller.isCompleted`, so the ring's completed branch is effectively unreachable in the current page flow.

### Tests present

- `test/features/good_deeds/custom_tasbih_controller_test.dart` — 6 unit tests: target completion, empty/invalid target handling, reset, `clear`, unlimited counting, and fresh-controller non-persistence.
- `test/features/good_deeds/tasbih_history_store_test.dart` — 5 unit tests: newest-first save/date, unlimited entry count, clear, corrupted JSON, malformed-entry filtering.
- `test/features/good_deeds/good_deeds_page_test.dart` — 13 widget tests: initial input, suggestion filling, custom counting, target 100, unlimited target, save + dated history sheet, completion screen, reopen fresh session, edit back to input, ring-only tap behavior, mode switching, style preference persistence/restoration, and initial saved digital style.
- Running `flutter test test/features/good_deeds` in this checkout passes all 24 tests.
- Shared tests in `test/features/intelligent_reminders/` cover routine learning/planning/refresh generally, including `RoutineActivityType.tasbih` in pattern fixtures, but no Tasbih-specific test asserts that `GoodDeedsPage` writes the `tasbihSession` routine event.

---

## 8. Issues and limitations

### Confirmed bugs / behavior risks

1. **No persistence of an active counting session.**
   - Count, dhikr text, target, session state, and start time exist only in `CustomTasbihController` inside the page. Closing the app/process, disposing the page, or navigating back to home loses the in-progress count silently. Only manual history saves and the style preference survive.
   - The app explicitly tests `leaving and reopening starts a fresh in-memory session`, confirming this is current behavior rather than an accident of missing setup.

2. **Routine event is recorded at most once per page lifetime after reset, and completion can be skipped after a partial save.**
   - `_routineEventRecorded` is set to `true` before the async write and reset only in `_start()`.
   - Counter `تصفير` and completion `ابدأ من جديد` call `resetCount()`, which does not reset `_routineEventRecorded` and reuses the same `sessionId`.
   - Therefore, after saving once or completing once, resetting and counting the same dhikr to completion again produces **no new routine event**.
   - If the user taps `حفظ` at count 5 and later completes 33, the routine event was already written with `count: 5` (at save time), and completing the target does not write a completion event or update the count.
   - `_recordRoutineEvent` also does not await or catch errors from `tasbihSession`; a failed Drift write can surface as an unhandled async error and the event is silently lost.

3. **Progress is lost without warning when starting a new edit.**
   - From an active session, `تغيير الذكر` → `ابدأ التسبيح` calls `start()`, which resets count to 0 and creates a new session without confirmation, even for the same text. Combined with the lack of draft persistence, accidental taps can lose unsaved counts.

4. **History saves can duplicate entries and report success on storage failure.**
   - The save action is not disabled after a successful save, and completion/counter save methods do not check whether an identical snapshot is already saved. Repeated taps create duplicate history records.
   - `TasbihHistoryStore.add` is a non-atomic load → prepend → persist sequence; overlapping saves (quick double taps) can race and lose entries from concurrent reads/writes.
   - `_persist` catches write errors and only calls `debugPrint`; the page still shows the success snackbar `حُفظ ... في السجل` even if SharedPreferences writing failed.
   - `TasbihHistoryStore.add` ignores failed writes in its returned list, so callers cannot tell whether data was actually persisted.

5. **Beads are visual-only; the screen's only bead-mode tap target is the separate ring.**
   - `TasbihBeadStrand` renders beads and a thread and even exposes `onTap`, but `GoodDeedsPage` passes no `onTap`; tapping the beads does nothing. The `TasbihBeadStrand` semantics label `خيط السبحة` also indicates a button only if `onTap != null` (false here), while the actual counting target is the ring below. This can confuse users who expect to tap the beads; the widget test `only the tasbih ring counts, not the whole screen` confirms the behavior.

6. **Reset paths are inconsistent.**
   - Counter `تصفير` asks for confirmation; completion `ابدأ من جديد` resets immediately with no dialog. `resetCount()` itself does nothing when count is 0, and because it keeps the same session ID/start time and page routine-event flag, it does not align with a fresh session.

7. **Digital LCD display saturates while the logical count does not.**
   - `_SevenSegmentNumber` clamps display text to `999999`; unlimited mode or an extreme session can count beyond that while the LCD freezes at `999999`. The summary text uses the true count.

8. **Style preference loads asynchronously, causing an initial-mode flash.**
   - Default `_style` is `beads`; a saved `digital` preference is applied after `SharedPreferences.getInstance()` resolves, so the first frames can render the bead UI before switching to digital. `_styleChosenByUser` guards against a late load overwriting an explicit toggle, not against the initial visual switch.

9. **Hardcoded colors in the digital device ignore the theme palette.**
   - `TasbihDigitalCounter` uses fixed brown/cream/tan colors rather than `WorshipPalette`, unlike the rest of the page; in dark mode the device remains light-styled.

10. **Routine event side effects are separated from immediate UI feedback.**
    - `tasbihSession(...)` returns a `Future<void>` but `_recordRoutineEvent()` discards it. There is no confirmation that routine tracking recorded the session, no retry, and no immediate refresh of intelligent-reminder patterns/notifications. If the routine feature later refreshes only on its own page/settings interaction, the new event is not reflected until then.

### Missing functionality / not implemented

- **No prebuilt dhikr content or integration with Azkar.** Only seven hardcoded suggestion chips and free text are available; there is no searchable dhikr library, translations, transliteration, audio, sources, or Azkar category connection.
- **No favorites/bookmarks of phrases**, saved custom dhikr list, editing/deleting individual history entries, or per-session details (duration, startedAt, mode).
- **No automatic history recording** on completion; user must tap save. No history of unsaved sessions.
- **No active-session restoration** after app restart/process death or page navigation; no draft auto-save.
- **No daily targets, streaks, statistics, aggregate totals, or charts.**
- **No Tasbih-specific reminders/notifications**, no sound/vibration settings, no counter speed/auto-count, no volume-button or hardware-key counting, no screen-awake preference.
- **No Settings integration.** `PLAN.md` mentions “preserve and clarify preferred tasbih mode” and settings verification, but `settings_page.dart` has no Tasbih section; the only mode preference is the in-page toggle. There is also no per-mode setting for haptics/theme.
- **No localization.** All visible strings and pluralization are hardcoded Arabic in Dart; no ARB/localization files.
- **No backend/API/cloud sync** of any kind; all data is local, and no export/import or cross-device sync exists.
- **No undo for `مسح السجل`**, no per-entry clear; clearing history does not affect routine events in Drift, so the two local records can diverge.
- **No mode-specific counting differences** despite being presented as two modes; only presentation differs. The `TasbihBeadStrand` `onTap` API is unused, and the progress ring's `completed` visual branch is effectively unreachable from the page.

### Edge cases and data-validation observations

- `TasbihHistoryEntry.fromJson` requires non-empty dhikr, int target/count and `count >= 0`, but does not restrict `target` to `[33, 100, 1000, 0]` and does not require `count <= target`. A corrupt or externally edited preference can therefore load arbitrary targets/counts.
- Invalid/missing `savedAt` silently becomes `DateTime.now()`, shifting older entries to the top of the sorted list. Whole invalid JSON returns `[]` without clearing the corrupt key; the next `add()` overwrites it only if persistence succeeds.
- History sorting uses `savedAt` descending, and the sheet groups by `arabicDateLabel`; entries with fallback “now” dates can appear under `اليوم`.
- The 200-entry cap silently drops oldest entries with no warning/archival.
- If SharedPreferences contains a non-List JSON value, `load()` returns empty without cleaning it. If an entry map has a valid count but invalid `dhikr`, it is dropped.
- `TasbihHistoryStore` has no change-notification stream; if an entry is added while the history sheet were open (not possible through the modal UI, but possible in code/tests), the sheet would not refresh.
- `_saveToHistory` returns early for count 0/no dhikr, but the completion save button is always shown after completion (count is at target), and the counter `حفظ` is disabled at count 0. Snackbars use the captured count; subsequent rapid taps do not change the already scheduled snackbar text.
- The controller `start()` silently ignores an unknown target and keeps the previous `_target` rather than erroring; UI chips prevent this path, but direct controller callers can pass an invalid value (tested: target 7 leaves default 33).
- `clear()` resets `_target` to 33 but is unused by the page; if future UI uses it, behavior is defined by tests.
- Unlimited mode uses `_target == 0`; if a future target value were negative, `isUnlimited` checks `<= 0` in UI widgets and `== 0` in controller (`isUnlimited`), a potential inconsistency for invalid negative targets not reachable via UI.
- No limit on dhikr text length; long text is scaled down by length buckets and constrained by `maxLines: 3` in the input, but very long saved text is truncated to two lines in history tiles and may shrink to the minimum 18–20 px font in display.
- Bead mode with target 1000 constructs a 1000-item horizontal lazy list; performance is likely acceptable because `ListView.builder` is lazy, but scroll extent and accessibility traversal are large.

### Testing gaps

- No test asserts that `GoodDeedsPage` writes the `tasbihSession` routine event, that it is written once, or what happens on reset/re-save/partial save.
- No test covers Drift failure, unawaited async errors, SharedPreferences write failures, double-tap duplicate saves, concurrent `add()` calls, or the false-success snackbar.
- No test covers the 200-entry cap, invalid/negative/oversized targets in persisted JSON, invalid `savedAt`, non-List JSON cleanup, or `TasbihHistorySheet` live/clear failure paths.
- No test covers the reset confirmation dialog behavior, completion's no-confirm reset, losing progress on `تغيير الذكر` → start, or rapid mode toggles during preference load.
- No accessibility/widget tests for the bead strand's non-interactive state, digital LCD semantics, semantics labels/enabled states, or RTL/dark/small-screen rendering beyond the basic 390×844 light-theme page tests.
- No test for `/good-deeds` auth redirect or navigation back via `context.go(AppRoutes.home)` in the global router.
- No integration test for the intelligent-reminders consumer of tasbih routine events beyond the generic learner/planner fixtures.
