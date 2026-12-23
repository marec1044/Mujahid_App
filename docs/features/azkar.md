# الأذكار (Azkar / Adhkar) — Technical Audit

Read-only technical audit of the Azkar feature in the Mujahid / Wird project. The feature is implemented under `lib/features/adhkar/` (the code uses the spelling `adhkar`). Every statement below describes the current checked-out code; confirmed behavior, confirmed defects, and recommendations are separated.

> **Important content-count correction**
>
> The audit brief refers to **49 Azkar items and 7 sections**, and `PLAN.md` still says "Adhkar currently contains 49 records". That figure is historical: it matches the earlier Kingaoi/Hisn dataset at commit `6af5883` (and the original `LICENSE_ADHKAR.md` text at that revision).
>
> The current `assets/data/adhkar.json` contains **299 entries across 14 categories**. The current app loads, counts, and displays 299 entries in 14 categories. Other files still contain conflicting stale figures: `LICENSE_ADHKAR.md` says 302, a repository test expects 302, and `assets/data/adhkar.bak.json` contains 318 entries. The live behavior is 299/14.

## 1. Feature overview

### Purpose and user interaction

Azkar is a local, offline-first collection of daily remembrances (*adhkar*) grouped into categories (morning, evening, sleep, etc.). Users browse categories, start a category "wird" (session), read one dhikr at a time with a tap counter, complete each dhikr up to its target repeat count, and receive a completion screen with session statistics. Completed dhikrs are marked with a check for 24 hours. The feature also contains local Android reminder scheduling (morning/evening and general throughout-the-day notifications) and a separate floating-overlay experiment whose control UI is currently not mounted.

User-facing interactions implemented:

- **Browse categories**: Home → "الأذكار" card opens `/adhkar`, showing total entry/category counts and a category card list.
- **Open a category**: tapping a category card ensures a session exists and navigates to `/adhkar/:categoryId`.
- **View session progress**: category page shows number of completed dhikrs, completed repeats out of total repeats, progress bar/percentage, a list of dhikrs with status icons, and a "متابعة الورد" button.
- **Read and count**: tapping a dhikr tile opens `/adhkar/:categoryId/dhikr/:index`; tapping the circular counter increments the count up to the target. On completion the UI automatically advances to the next incomplete dhikr after 800 ms (950 ms when the whole session finishes).
- **Copy/share**: each dhikr page has "نسخ" (copy text + source to clipboard, Snackbar confirmation) and "مشاركة" (share via `share_plus`, with failure Snackbar).
- **Pause/exit**: a bottom sheet offers "متابعة الورد" or "الخروج إلى الأذكار"; text states progress is saved.
- **Complete a category**: after all dhikrs in the category hit their target, `/adhkar/:categoryId/complete` shows completion stats and allows starting a fresh session.
- **24-hour check marks**: completed dhikrs stay marked in category lists and sessions for 24 hours, then reset.
- **Notification settings**: Settings → "مركز الإشعارات" → Azkar controls let the user enable/disable morning+evening reminders, set separate morning/evening times, enable general daytime reminders, and choose general reminder density (90/30/10 minutes).
- **Notification navigation**: tapping an Azkar reminder opens `/adhkar/morning`, `/adhkar/evening`, or `/adhkar` depending on reminder kind.
- **Routine event recording**: completing a full category session records an `adhkar` event in the local routine (`routine_events`) database for "مجاهد يتعلم روتيني".

### Screens and related UI

#### 1. Categories — `AdhkarCategoriesPage` (`/adhkar`)

- `AppPageScaffold` with shared `AppTopBar` titled "الأذكار"; back pops if possible, otherwise goes to `/home`.
- Loads all categories through `FutureBuilder<List<AdhkarCategory>>`.
- Loading shows a `CircularProgressIndicator`; repository/DB errors show "تعذّر تحميل الأذكار" + "حاول مرة أخرى بعد قليل." (no retry button, only header back).
- Success shows:
  - heading "أذكارك اليومية",
  - subtitle "اختر وردك وابدأ بهدوء، خطوة خطوة.",
  - summary `"${totalDhikrs} أذكار في ${categories.length} فئة"` in Arabic-Indic digits (currently "٢٩٩ أذكار في ١٤ فئة"),
  - one `AdhkarCategoryCard` per category.
- An **empty table** (no rows) is not an error: it renders "٠ أذكار في ٠ فئة" and an empty list.

#### 2. Category session / wird — `AdhkarSessionPage` (`/adhkar/:categoryId`)

- Loads one category by slug; unknown category shows `AdhkarUnknownPage` ("هذا الورد غير متوفر" + return button to `/adhkar`).
- Top bar title is the category title; back always goes to `/adhkar`.
- Gets/creates an in-memory `AdhkarSessionController` from `AdhkarSessionStore.instance.sessionFor(category)`.
- Listens to both `controller` and `AdhkarCompletionStore.instance`.
- Header shows category icon (`adhkarCategoryIcon` hardcoded by slug), `sessionTitle`, and `sessionStats` (count of dhikrs + total repeats).
- Progress card:
  - label from `completedDhikrLabel`,
  - percentage of completed repeats / total repeats,
  - bar,
  - `"${completedRepeats} من ${totalRepeats} تكرارات في الجلسة"`.
- Dhikr list: `AdhkarDhikrTile` per dhikr with title, repeat label, status ("تمت القراءة", `"<count> من <target> • قيد القراءة"`, or "لم يبدأ"), and icon (check, play, book). Completion is true if the session count reached target **or** `AdhkarCompletionStore` has a non-expired check mark for the dhikr ID.
- Footer text `"جلستك محفوظة: تابع من حيث توقفت."` and "متابعة الورد" navigating to the current session's `resumeIndex` (first unfinished dhikr after or wrapping around; falls back to 0 when all are complete).
- Tapping any tile navigates directly to that dhikr index.

#### 3. Dhikr reader / counter — `AdhkarDhikrPage` (`/adhkar/:categoryId/dhikr/:index`)

- Loads category by slug; unknown category shows `AdhkarUnknownPage`.
- Uses `sessionFor(category)..selectDhikr(widget.index, notify: false)` during build to sync the controller, because `go_router` may reuse the page when only the index changes.
- Header: category title, back to session, close to `/adhkar`, progress `"N من M"`, and a segmented progress bar (accent for completed, heading color for current, track for pending).
- Dhikr card (`_DhikrTextCard`):
  - derived title and normalized text (with `normalizeUthmaniSukun`), rendered via `HafsText`; title/text use the Hafs font (`KFGQPCUthmanicHafs` via `MujahidFonts.applyHafs`; the page style's `QuranUthmani` font family is overridden by `HafsText`),
  - source line,
  - `"التكرار المطلوب: <target> مرات"` (the label is hardcoded "مرات" even when target is 1),
  - copy and share buttons.
  - `virtue` is not displayed.
- `AdhkarCounterDial`:
  - 184×184 circular progress with count/target and progress ring,
  - haptic `HapticFeedback.lightImpact()` on tap,
  - completed state shows check and "تمّ الذكر", otherwise "اضغط للعد",
  - disabled while `_advancing` after a completion,
  - semantics label "عداد التكرار", value uses Western digits `${count} من ${target}`.
- Below dial: guidance copy ("بعد الضغط تنتقل تلقائيًا..." / "بعد إتمام التكرارات...").
- Bottom actions: "السابق" (go to previous index, or to the session page if at index 0) and "إيقاف مؤقت" (pause sheet). No explicit "next" button; advancement is automatic.
- Auto-advance logic:
  - after a tap returning `dhikrCompleted` waits 800 ms then navigates to `nextIncompleteIndex()` or completion if none;
  - after `sessionCompleted` waits 950 ms then navigates to `/adhkar/:categoryId/complete`;
  - if the page is disposed before the delay finishes, no navigation occurs.
- Pause sheet: "الجلسة متوقفة مؤقتًا", "تقدّمك محفوظ، ويمكنك المتابعة من حيث توقفت.", "متابعة الورد" closes sheet, "الخروج إلى الأذكار" closes sheet and goes to `/adhkar`.

#### 4. Completion — `AdhkarCompletionPage` (`/adhkar/:categoryId/complete`)

- Loads category by slug; unknown category shows `AdhkarUnknownPage`.
- Top bar title is category title; back goes to `/adhkar` (not back to the session).
- Uses `sessionFor(category)` and renders completion content **without checking that the session is actually finished** (see Issues).
- Content:
  - static check badge (no entrance animation),
  - `"أتممت ${category.wirdLabel}"`,
  - dua text,
  - stats cards: `completedDhikrCount / dhikrCount` labeled "أذكار مكتملة" and `totalTaps` labeled "تكرارات الذكر" (from the in-memory controller),
  - session time (`controller.elapsedMinutes`, rounded up, minimum 1) labeled "وقت الجلسة", plus `category.completionNote` ("حُفظ اكتمال وردك."),
  - button "العودة إلى الأذكار": calls `AdhkarSessionStore.instance.startFresh(category)` and goes to `/adhkar`.
- The completion button resets the in-memory session counts but does not clear the 24-hour persisted completion marks.

#### 5. Unknown-category state — `AdhkarUnknownPage`

Shared fallback for unknown category IDs on session, dhikr, and completion routes. Header "الأذكار", message "هذا الورد غير متوفر", and return button.

#### 6. Notification settings UI — `AdhkarScheduleControls` inside Settings

Mounted in `SettingsPage` under "_NotificationsCenter" ("مركز الإشعارات" / "كل الإشعارات في مكان واحد") together with the Intelligent Reminders settings tile and Adhan settings card.

- Card 1: switch "إشعارات الأذكار العامة" with subtitle "أذكار متنوعة خلال الفترة التي تختارها". When on, reveals:
  - dropdown "كثافة الإشعارات" with values 90 = "نادر", 30 = "عادي", 10 = "عالي",
  - explanatory text claiming notifications run during the day and stop automatically in quiet hours from 11 PM to 7 AM (not the actual defaults; see Issues).
- Card 2: master switch "أذكار الصباح والمساء" with subtitle "تذكير يومي بوقت مستقل لكل ورد". When on or when legacy partial state exists, shows "وقت أذكار الصباح" and "وقت أذكار المساء" time tiles (opening `showTimePicker`).
- Legacy partial-schedule warning: "إعدادك السابق يفعّل وردًا واحدًا فقط. تشغيل المفتاح يفعّل الصباح والمساء معًا."
- Busy state disables switches/time tiles and shows `LinearProgressIndicator`; error text shows `store.error`.

#### 7. Floating adhkar panel — `FloatingAdhkarPanel` (not mounted)

The widget and native service exist, but `FloatingAdhkarPanel` is not instantiated or referenced by any screen, route, or test in the current checkout. It would request overlay permission, start/stop `FloatingDhikrService`, and use the 8 hardcoded strings in `floating_daily_adhkar.dart` (not Drift content). Because it is unreachable, the floating overlay is effectively dormant from the user's perspective.

### Counting, completion, favorites, tracking, customization

- Counting is **per session, in memory**. Taps increment only the current dhikr's count; once target is reached further taps return `ignored`; a session cannot count past a dhikr target.
- Completion is **per dhikr** (reaching repeat target) and **per category session** (all dhikrs complete).
- The only persisted completion state is a **24-hour check mark** per dhikr ID in `SharedPreferences`. It is not a daily/date-based tracker and is not stored per category beyond the globally unique dhikr ID.
- There is **no favorites feature** (no field, table, icon, or route).
- There is **no per-day history/statistics screen**, **no streak**, **no search**, **no bookmark/last-read position**, **no notes**, **no custom dhikr creation/editing**, and **no content download or remote update**.
- "Customization" is limited to notification schedule preferences (morning/evening times, general on/off, density). The user cannot customize target counts, categories, order, or text.
- Full-session completion additionally writes one routine event to the local Drift `routine_events` table for Intelligent Reminders.

## 2. Content architecture

### Source and provenance

- Primary bundled content: `assets/data/adhkar.json` (182,384 bytes, 2,393 lines in the current checkout).
- Original dataset attribution in `LICENSE_ADHKAR.md`: [Kingaoi/Hisn](https://github.com/Kingaoi/Hisn) `src/data.ts` under MIT, with locally maintained entries (`s-9`, `s-10`, `ap-5`, `ap-6` mentioned by the license), plus an additional Hisn al-Muslim source ([Jaguar16/open-hadith-data](https://github.com/Jaguar16/open-hadith-data)). Note: the current JSON contains `s-9`, `s-10`, and `ap-6`, but **not** `ap-5`, and the license's "302" count matches neither the current asset nor the current backup.
- Historical dataset: commit `6af5883` replaced placeholder content with a Kingaoi/Hisn dataset that had **49 entries across 7 sections**. That is the historical basis for the audit brief's 49/7 figure and the remaining line in `PLAN.md`. Commit `afc4158` replaced/expanded `adhkar.json` to the current dataset.
- `assets/data/adhkar.bak.json` exists in the repository with 318 entries across 14 sections (41 morning entries) but is not referenced by any Dart code or loader. It appears to be a backup artifact; it is not the live source.
- No remote server, CMS, API, or Firestore collection supplies Azkar content. All live content is bundled with the app binary and imported into local SQLite at startup.

### How content is represented

Current live JSON structure: a top-level JSON array of 299 objects, each with these fields (all required except `virtue`):

| JSON field | Type | Current data / mapping | Drift column |
| --- | --- | --- | --- |
| `id` | string | Globally unique (299 unique IDs), mixed prefixes such as `m-`, `e-`, `s-`, `n-`, `w-`, `f-`, `ap-`, `t-` | `id` (primary key) |
| `category` | string | 14 exact Arabic category names | `category` |
| `text` | string | Arabic dhikr body; no top-level title field | `text` (Dart field named `content`) |
| `repeatCount` | int | Target repeat count; present values 1, 3, 4, 7, 10, 33, 100; all > 0 | `repeatCount` |
| `source` | string | Citation/reference string; non-empty for all 299 entries | `source` |
| `virtue` | string or null | Optional virtue text; 29 non-null, 270 null | `virtue` (nullable) |

Fields present in the upstream source but not stored: optional `note` (explicitly documented as intentionally dropped because the table has no column). There are no title, translation, transliteration, audio, tags, order, or category-metadata fields in JSON.

### Actual categories and counts (299 entries / 14 sections)

The repository hardcodes display order and route slugs in `DriftAdhkarRepository._categoryOrder` and `_slug`:

| Display order | JSON category | Slug used in routes | Entries |
| --- | --- | --- | --- |
| 1 | أذكار الصباح | `morning` | 22 |
| 2 | أذكار المساء | `evening` | 24 |
| 3 | أذكار النوم | `sleep` | 29 |
| 4 | أذكار الاستيقاظ | `wake` | 5 |
| 5 | أذكار اللبس والوضوء والخلاء | `cleanliness` | 12 |
| 6 | أذكار الصلاة والوضوء | `prayer` | 53 |
| 7 | أذكار بعد الصلاة | `after_prayer` | 5 |
| 8 | أدعية الهم والكرب والوسوسة | `hardship` | 25 |
| 9 | أدعية الموت والمرض | `death` | 21 |
| 10 | أدعية المطر والريح والاستحضار | `weather` | 10 |
| 11 | أذكار الطعام | `food` | 14 |
| 12 | أدعية المجلس والزواج والفضائل | `social` | 18 |
| 13 | أذكار السفر | `travel` | 14 |
| 14 | فضل الذكر والأذكار الجامعة | `virtues` | 47 |

### Data models and fields

- **`Dhikr`** (`domain/entities/dhikr.dart`): immutable value object with `id`, `title`, `text`, `source`, `virtue?`, `targetCount`, `estimatedMinutes`; helper `isCompleteFor(count) => count >= targetCount`.
- **`AdhkarCategory`** (`domain/entities/adhkar_category.dart`): immutable value object with `id`, `title`, `subtitle`, `detail`, `sessionTitle`, `wirdLabel`, `completionNote`, `dhikrs`; computed `totalRepeats` and `estimatedMinutes`.
- **`AdhkarData` / `AdhkarCompanion`** (generated Drift row classes): table row representation with database column names. `content` Dart field maps to SQL column `text`.
- There is no `AdhkarProgress` entity or table.

### Repository-derived presentation metadata

`DriftAdhkarRepository._toCategory` and `_toDhikr` synthesize all non-content metadata:

- `title` = category name; `subtitle` = hardcoded `'وردٌ من الأذكار المأثورة'`; `detail` = `'<count> أذكار'`; `sessionTitle` and `wirdLabel` = `'ورد <category name with leading "أذكار " removed>'`; `completionNote` = hardcoded `'حُفظ اكتمال وردك.'`.
- Dhikr `title` is derived from the first clause of `text` split on newline, Arabic comma `،`, comma, period, colon, or Arabic semicolon `؛`; trailing punctuation is removed; if empty it becomes `'الذكر <N>'`; if longer than 48 characters it is truncated to 48 characters + `…`. The table has no title column.
- `estimatedMinutes` is computed as `max(1, ceil(repeatCount / 10))`; `AdhkarCategory.estimatedMinutes` sums these. Neither value is displayed in the current UI.
- `virtue` is loaded and mapped but not displayed in any current widget.

### How content is loaded and presented

1. `main.dart` calls `AdhkarLoader(database: AppDatabase.instance).loadIfNeeded()` during `_initializeApp()`, after SharedPreferences/schedule/Firebase initialization and before running the app routes.
2. `AdhkarLoader` reads `assets/data/adhkar.json` through `rootBundle.loadString(kAdhkarAssetPath)`, parses it in memory, checks `local_metadata` key `adhkar_content_version` against `kAdhkarContentVersion` (currently `6`).
3. If unchanged, it is a no-op. If changed/absent, it deletes all `adhkar` rows and batch-inserts all parsed rows inside one transaction, then upserts the version key.
4. Pages obtain `AdhkarRepositoryProvider.instance` (a `DriftAdhkarRepository` over `AppDatabase.instance`), call `getCategories()` or `getCategory(slug)` in a `FutureBuilder`, and render the resulting immutable entities.
5. Category order is sorted by hardcoded `_categoryOrder`; dhikrs within a category are sorted by the trailing numeric suffix of `id` (`_idNumber`), not by JSON array order or full ID. This reorders the sleep category relative to JSON because it mixes `s-*` and `n-*` IDs (for example `s-1..s-5`, `n-005`, `s-6..s-10`, `n-105...`). Other current categories happen to keep their JSON order.

### Content update support

- Content updates are **app-update only**: replace the bundled JSON and bump `kAdhkarContentVersion` (or clear the metadata version) so existing installs reload. There is no remote fetch, no in-app update button, no per-entry update, and no category management.
- If the JSON changes without bumping `kAdhkarContentVersion`, existing installations keep stale rows because the loader returns early based only on the version key. It does not verify row counts or content hashes.
- If loading/parsing fails, `main.dart` catches the error and only logs it; the app continues and pages see an empty table (not a load-error screen), because the repository query succeeds with zero rows.

## 3. Technical architecture

### Screens and widgets

| Layer | File(s) | Responsibility |
| --- | --- | --- |
| Routes/pages | `presentation/pages/adhkar_categories_page.dart`, `adhkar_session_page.dart`, `adhkar_dhikr_page.dart`, `adhkar_completion_page.dart` | Four screens listed in section 1 |
| Unknown state | `presentation/widgets/adhkar_unknown_page.dart` | Unknown-category fallback |
| Session UI widgets | `presentation/widgets/adhkar_category_card.dart`, `adhkar_dhikr_tile.dart`, `adhkar_counter_dial.dart` | Category row, dhikr status row, circular tap counter |
| Notification controls | `presentation/widgets/adhkar_schedule_controls.dart` | Settings switches, density dropdown, time tiles |
| Floating UI | `presentation/widgets/floating_adhkar_panel.dart` | Unused/dormant overlay control panel; native channel integration |
| Shared UI | `lib/shared/widgets/app_page_chrome.dart`, `hafs_text.dart`, `lib/shared/utils/arabic_digits.dart`, `arabic_text_formatters.dart`, `lib/app/theme/mujahid_fonts.dart` | Scaffold, top bar, cards, buttons, icon tiles; Hafs text rendering; Arabic digit formatting; U+06DF→U+0652 normalization |
| Formatting | `presentation/utils/adhkar_formatters.dart` | `repeatLabel`, `minutesUnit`, `completedDhikrLabel`, `sessionStats`; re-exports `arabicDigits` |

### Routes and navigation

Defined in `lib/app/router/app_routes.dart` and `lib/app/router/app_router.dart`:

| Route | Name | Screen | Entry points |
| --- | --- | --- | --- |
| `/adhkar` | `adhkar` | `AdhkarCategoriesPage` | Home services grid "الأذكار" via `context.go`; back from child screens; notification route for general reminders |
| `/adhkar/:categoryId` | `adhkar-session` | `AdhkarSessionPage` | Category card tap; notification route `/adhkar/morning` or `/adhkar/evening`; previous at index 0 |
| `/adhkar/:categoryId/dhikr/:index` | `adhkar-dhikr` | `AdhkarDhikrPage` | Session tile tap, footer "متابعة الورد"; auto-next/previous; `index` parsed with fallback 0 |
| `/adhkar/:categoryId/complete` | `adhkar-complete` | `AdhkarCompletionPage` | Auto-navigation after last dhikr; can also be opened directly (no guard) |

Navigation details:

- The router requires authentication once Firebase is initialized; `/adhkar*` routes are not auth routes and redirect unauthenticated users to `/login`.
- Category/session/dhikr/completion pages use `AppPageScaffold` with no bottom navigation.
- Categories back: `context.canPop() ? context.pop() : context.go('/home')`.
- Session/dhikr/completion internal navigation uses `context.go(...)` rather than push, replacing the route stack for those paths; the dhikr page still has explicit back/close controls.
- Warm notification taps enter `MujahidApp` via native `onNewIntent` → method channel `openNotificationRoute`; `MujahidApp._openAdhkarRoute` only accepts `/adhkar`, `/adhkar/morning`, or `/adhkar/evening` and calls `appRouter.go`.
- Cold notification taps are read via `getNotificationRoute` in `MujahidApp.initState`, then routed to `/splash?returnTo=<route>`; `SplashPage` awaits `AppBootstrap.ready` and then navigates to `returnTo` (or `/home`).
- Android `PrayerNextNotification` also has an "الأذكار" action routing to `/adhkar`.

### State management and controllers

Azkar does **not** use Bloc/Cubit or Provider. Its state is a combination of:

- Local widget `State` + `FutureBuilder` per page for loading categories from Drift.
- Singleton `AdhkarSessionStore` mapping `categoryId -> AdhkarSessionController`.
- `AdhkarSessionController extends ChangeNotifier`: per-category session state (`_counts` list, `_currentIndex`, `_startedAt`, `_finishedAt`, `_finished`); callback hooks `onDhikrCompleted` and `onSessionCompleted`; methods `selectDhikr`, `tap`, `reset`, `resetDhikr`, `nextIncompleteIndex`, `resumeIndex`, `isDhikrComplete`, `isComplete` predicates. It is an in-memory presentation-layer controller, not a persisted domain service.
- Singleton `AdhkarCompletionStore extends ChangeNotifier`: `Map<String, DateTime> _completedAt`, SharedPreferences key `adhkar_completed_at_v1`, 24-hour retention; methods `load`, `isCompleted`, `completedAt`, `markCompleted`, `purgeExpired`, `clear`.
- Singleton `AdhkarScheduleStore extends ChangeNotifier`: schedule preferences, SharedPreferences key `adhkar_schedule_v1`, async load, change-with-rollback, optional `onScheduleChanged` callback wired to the notification scheduler.
- `AdhkarSessionStore` listens to `AdhkarCompletionStore`; when a completion expires it resets that dhikr's count in any active session controller.

### Services and repositories

- **`AdhkarRepository`** (domain interface): `Future<List<AdhkarCategory>> getCategories()` and `Future<AdhkarCategory?> getCategory(String id)`.
- **`DriftAdhkarRepository`**: production implementation. Read-only; queries `AppDatabase` table `adhkar`; no caches, no streams, no writes. `getCategory` calls `getCategories()` and scans in memory. It converts DB rows into entities and synthesizes presentation metadata/order/slugs.
- **`AdhkarRepositoryProvider`**: static service locator exposing `instance` (`DriftAdhkarRepository(database: AppDatabase.instance)`) and a test-only `override` setter.
- **`AdhkarLoader`** (`lib/core/database/adhkar_loader.dart`): content import service over `AppDatabase` and a JSON reader (default `rootBundle.loadString`); validates JSON types and replaces the table transactionally.
- **`AdhkarSessionStore` / `AdhkarSessionController`**: in-memory session service/controller; records routine completion via `RecordRoutineCompletion`.
- **`AdhkarCompletionStore`**: SharedPreferences persistence for 24-hour check marks.
- **`AdhkarScheduleStore`** and **`AdhkarNotificationScheduler`** (`lib/core/notifications/adhkar_notification_scheduler.dart`): schedule preferences and Android notification scheduler gateway.
- **`RecordRoutineCompletion`** (`features/intelligent_reminders/domain/use_cases/record_routine_completion.dart`): writes `adhkarSession` events through `DriftRoutineEventRepository` into Drift `routine_events`.
- No backend API, Firestore repository, or authentication-bound progress repository exists for Azkar.

### Backend and external APIs

- **Content backend**: none; bundled JSON asset → local SQLite.
- **Progress backend**: none; SharedPreferences (24h marks, schedule) and in-memory session; routine events in local Drift.
- **Firebase**: not used by the Azkar feature itself; only the app-wide auth gate/router uses Firebase Auth. No Firestore rules, indexes, or Cloud Functions mention Azkar.
- **External packages**: `drift`, `sqlite3`, `shared_preferences`, `go_router`, `share_plus`, `flutter_local_notifications` (permission request), `url_launcher` not used by Azkar, Android native `MethodChannel`s (`com.example.mujahid/adhkar_reminders`, `com.example.mujahid/floating_adhkar`) plus `RoutineNotificationScheduler` channel for permission status.

## 4. Local database

### Drift tables and operations connected to Azkar

`AppDatabase` (`lib/core/database/app_database.dart`) schema version `4`. Tables registered: `ThrowawayEntries`, `Adhkar`, `LocalMetadata`, `QuranSurahs`, `QuranAyahs`, `RoutineEvents`. Azkar touches three of these:

#### 1. `adhkar` table (`lib/core/database/tables/adhkar_table.dart`)

Columns (SQL names):

| Column | Type | Constraints / notes |
| --- | --- | --- |
| `id` | TEXT | Primary key; globally unique dhikr ID from JSON |
| `category` | TEXT | Exact category string from JSON |
| `text` | TEXT | Dhikr body (`content` Dart field) |
| `repeatCount` | INTEGER | Target repeat count |
| `source` | TEXT | Citation/reference |
| `virtue` | TEXT nullable | Optional virtue |

Operations:

- `AdhkarLoader._storedVersion()`: `select(localMetadata)..where(key == 'adhkar_content_version')` `getSingleOrNull()`.
- `AdhkarLoader.loadIfNeeded()`: on version mismatch, within `database.transaction`:
  - `delete(database.adhkar).go()` (full table delete),
  - `batch.insertAll(database.adhkar, entries)` (all 299 companion inserts),
  - `into(localMetadata).insertOnConflictUpdate(...)` setting version.
- `DriftAdhkarRepository.getCategories()`: `database.select(database.adhkar).get()` (all rows, ordered only by in-memory sort after grouping; no SQL WHERE/ORDER BY).
- No updates or deletes by feature UI; no streams; no user progress columns.

Content is **bundled** (JSON asset) and copied into this local table; the table is read-only after import.

#### 2. `local_metadata` table (`lib/core/database/tables/local_metadata_table.dart`)

Columns: `key` TEXT primary key, `value` TEXT. Used by `AdhkarLoader` key `adhkar_content_version` to avoid reloading; value is `kAdhkarContentVersion` (`6`). Operations are select + `insertOnConflictUpdate`. It is independent of Drift's schema version, so content can reload without a DB migration.

#### 3. `routine_events` table (`lib/core/database/tables/routine_events_table.dart`) — indirect cross-feature write

Columns: `id` TEXT primary key, `activityType` TEXT, `activityKey` TEXT, `occurredAt` DATETIME, `durationSeconds` INTEGER nullable, `count` INTEGER nullable.

Connected operation: when an Azkar category session completes, `AdhkarSessionController` invokes `onSessionCompleted`; `AdhkarSessionStore` calls `RecordRoutineCompletion.adhkarSession(...)`, which uses `DriftRoutineEventRepository.record` → `insertOnConflictUpdate` on `routine_events` with:

- `id` = `adhkar:<categoryId>:<session.startedAt.microsecondsSinceEpoch>`
- `activityType` = `adhkar`
- `activityKey` = category ID (slug)
- `occurredAt` = `DateTime.now()`
- `durationSeconds` = session elapsed seconds at completion
- `count` = null

`DriftRoutineEventRepository` also exposes `load({activityType, since})` and `purgeBefore`; the Intelligent Reminders feature reads these events via `GetRoutinePatterns` / `LearnRoutinePatterns` and cleans up older events. Azkar itself does not read `routine_events`; the write is fire-and-forget (future not awaited in `AdhkarSessionStore` and no error handling there).

### Bundled vs locally generated data

| Data | Where stored | Persistence |
| --- | --- | --- |
| 299 dhikr entries, 14 categories | `assets/data/adhkar.json`, imported to Drift `adhkar` | App asset; table rebuilt on version bump |
| Content version marker | Drift `local_metadata` key `adhkar_content_version` | Local SQLite file `<documents>/mujahid.sqlite` |
| Full-session routine completion metadata | Drift `routine_events` | Local SQLite file |
| Completed dhikr check marks (24h) | SharedPreferences `adhkar_completed_at_v1` JSON map `{dhikrId: epochMs}` | Local preferences |
| Active session counts/current index/timestamps | `AdhkarSessionStore` in-memory singleton | **Not persisted**; lost on process death |
| Reminder settings | SharedPreferences `adhkar_schedule_v1` JSON | Local preferences |
| Native reminder schedule settings/next due times/last text | Android SharedPreferences `adhkar_native_schedule` | Native local prefs |
| Floating overlay active state/items | Native SharedPreferences `floating_adhkar`; service process | Not wired to current UI |

### User progress persistence details

- **Counts**: only in memory per session; not written to Drift or SharedPreferences. Navigating between Azkar pages keeps them because the singleton controller lives for the process. Killing/restarting the app resets all counts, current index, and session elapsed time.
- **Completion states**:
  - each time a dhikr reaches its target, `onDhikrCompleted` calls `AdhkarCompletionStore.markCompleted(dhikr.id)`, which records the timestamp in memory and asynchronously persists the whole map to SharedPreferences;
  - check mark valid for 24 hours from that timestamp (`now.difference(completedAt) >= 24h` expires);
  - `load()` at startup restores only non-expired entries;
  - `isCompleted()` lazily removes an expired entry and schedules `notifyListeners`; `purgeExpired()` is called on `AppLifecycleState.resumed` in `MujahidApp`;
  - `AdhkarSessionStore` listens for completion-store notifications and calls `controller.resetDhikr(i)` for any dhikr counted complete whose persisted mark has expired;
  - these marks are device-local, not keyed by Firebase uid, and not synced across devices.
- **Category session completion** writes a routine event (above), but the completion screen statistics (`completedDhikrCount`, `totalTaps`, elapsed time) come from the current in-memory controller and are not persisted.

### Retrieval, updates, relationships, migrations

- Retrieval is full-table select from `adhkar`, grouped/sorted in Dart; no indexes beyond primary key, no foreign keys, no joins. `local_metadata` and `routine_events` are separate tables with no FK relationship to `adhkar`/categories.
- Updates are only content-version replacement (`delete all + insert all`) and routine event upserts; there is no update path for user progress in Drift.
- `AppDatabase.schemaVersion = 4`. `MigrationStrategy.onUpgrade`:
  - `from < 2`: creates `adhkar` and `local_metadata`,
  - `from < 3`: creates `quranSurahs`, `quranAyahs` (does not drop Azkar data),
  - `from < 4`: creates `routineEvents`.
- `test/core/database/app_database_migration_test.dart` verifies v2→v3 preserves Azkar rows, though its assertion expects 302 rows (stale vs current 299).

## 5. File responsibility map

| File Path | Responsibility | Role in Azkar |
| --- | --- | --- |
| `lib/features/adhkar/domain/entities/adhkar_category.dart` | `AdhkarCategory` entity and repeat/minutes getters | Domain model for a category/session |
| `lib/features/adhkar/domain/entities/dhikr.dart` | `Dhikr` entity, `virtue?`, target count, completion helper | Domain model for one dhikr |
| `lib/features/adhkar/domain/repositories/adhkar_repository.dart` | Abstract read-only content repository interface | Domain persistence boundary |
| `lib/features/adhkar/data/repositories/adhkar_repository_provider.dart` | Static service locator with test override | Repository dependency access |
| `lib/features/adhkar/data/repositories/drift_adhkar_repository.dart` | Drift read implementation, category order/slugs, title/metadata heuristics | Production content repository |
| `lib/features/adhkar/presentation/state/adhkar_session_controller.dart` | In-memory tap counter/session state machine and ChangeNotifier | Counting/completion business logic |
| `lib/features/adhkar/presentation/state/adhkar_session_store.dart` | Singleton session map, callbacks, expiry listener, routine event recording | Session lifecycle across pages |
| `lib/features/adhkar/presentation/state/adhkar_completion_store.dart` | 24-hour dhikr completion persistence in SharedPreferences | Local completion tracking |
| `lib/features/adhkar/presentation/state/adhkar_schedule_store.dart` | Reminder preference state, validation, persistence, rollback, time helpers | Notification configuration state |
| `lib/features/adhkar/presentation/pages/adhkar_categories_page.dart` | Category list, totals, loading/error/empty UI | Main Azkar screen |
| `lib/features/adhkar/presentation/pages/adhkar_session_page.dart` | Category progress, dhikr list, resume action | Wird/session screen |
| `lib/features/adhkar/presentation/pages/adhkar_dhikr_page.dart` | Dhikr display, counter, copy/share, auto-advance, pause sheet | Reader/counter screen |
| `lib/features/adhkar/presentation/pages/adhkar_completion_page.dart` | Completion stats/time and restart action | Completion screen |
| `lib/features/adhkar/presentation/widgets/adhkar_category_card.dart` | Category card and category icon mapping | Category list item |
| `lib/features/adhkar/presentation/widgets/adhkar_dhikr_tile.dart` | Dhikr status row in session list | Session list item |
| `lib/features/adhkar/presentation/widgets/adhkar_counter_dial.dart` | Circular tap counter with progress/haptics/semantics | Counter widget |
| `lib/features/adhkar/presentation/widgets/adhkar_unknown_page.dart` | Unknown category fallback UI | Error/edge route UI |
| `lib/features/adhkar/presentation/widgets/adhkar_schedule_controls.dart` | Settings switches, interval dropdown, time pickers, errors | Notification settings UI |
| `lib/features/adhkar/presentation/widgets/floating_adhkar_panel.dart` | Overlay permission/start/stop panel (currently unmounted) | Dormant floating UI |
| `lib/features/adhkar/presentation/data/floating_daily_adhkar.dart` | 8 hardcoded strings for floating overlay | Dormant overlay content |
| `lib/features/adhkar/presentation/utils/adhkar_formatters.dart` | Arabic plural/label helpers; re-exports digit conversion | UI formatting |
| `lib/core/database/tables/adhkar_table.dart` | Drift `Adhkar` table definition | Content schema |
| `lib/core/database/tables/local_metadata_table.dart` | Drift key/value metadata table | Content version storage |
| `lib/core/database/tables/routine_events_table.dart` | Drift routine event table | Indirect session-completion event storage |
| `lib/core/database/adhkar_loader.dart` | Asset JSON parser and transactional table importer | Startup content loader |
| `lib/core/database/app_database.dart` | Shared Drift database, schema version 4, migrations | Database owner |
| `lib/core/database/app_database.g.dart` | Generated Drift table/data/companion code | Generated DB bindings |
| `test/core/database/app_database_migration_test.dart` | Verifies schema migrations preserve Azkar | Migration test |
| `lib/core/notifications/adhkar_notification_scheduler.dart` | Permission check and MethodChannel config for Azkar reminders | Android notification gateway |
| `lib/app/router/app_routes.dart` | Route constants/helpers for `/adhkar*` | Route definitions |
| `lib/app/router/app_router.dart` | Registers four Azkar routes and auth redirect | Navigation wiring |
| `lib/app/mujahid_app.dart` | Cold/warm Azkar notification route handoff; resume purge/schedule apply | App-level notification bridge |
| `lib/main.dart` | Loads schedule, applies reminders, initializes Firebase, runs `AdhkarLoader.loadIfNeeded`, loads completion store | Bootstrap orchestration |
| `lib/features/home/presentation/pages/home_page.dart` | "الأذكار" services-grid entry; uses `AppAssets.adhkarPattern` decoratively | Entry point |
| `lib/features/settings/presentation/pages/settings_page.dart` | Renders `AdhkarScheduleControls` in Notification Center; loads schedule | Settings integration |
| `lib/features/intelligent_reminders/domain/use_cases/record_routine_completion.dart` | `adhkarSession`/`tasbihSession`/`quranSession` event recorders | Routine event writer |
| `lib/features/intelligent_reminders/data/repositories/drift_routine_event_repository.dart` | Drift upsert/load/purge for routine events | Routine event persistence |
| `lib/features/intelligent_reminders/domain/entities/routine_activity_type.dart` | Includes `adhkar` activity type | Routine event model |
| `lib/features/intelligent_reminders/domain/entities/routine_completion_event.dart` | Event payload model | Routine event model |
| `lib/shared/widgets/app_page_chrome.dart` | Shared scaffold, top bar, cards, buttons, icon tiles | Shared UI dependency |
| `lib/shared/widgets/hafs_text.dart` | Hafs font rendering; UI-font punctuation spans | Shared text rendering |
| `lib/shared/utils/arabic_digits.dart` | Arabic-Indic digit conversion | Formatting helper |
| `lib/shared/utils/arabic_text_formatters.dart` | `normalizeUthmaniSukun` U+06DF→U+0652 | Text normalization |
| `lib/app/theme/mujahid_fonts.dart` | Hafs font family and fallback config | Font dependency |
| `assets/data/adhkar.json` | Live bundled 299-entry/14-category content | Content source |
| `assets/data/adhkar.bak.json` | 318-entry backup data not referenced by code | Unused artifact |
| `LICENSE_ADHKAR.md` | Content attribution/licence (counts stale: says 302; missing `ap-5`) | Licensing documentation |
| `pubspec.yaml` | Declares `assets/data/adhkar.json`, `assets/`, Hafs font, drift/shared_preferences/share_plus dependencies | Build config |
| `android/app/src/main/kotlin/com/example/mujahid/MainActivity.kt` | MethodChannel handlers for `adhkar_reminders` and `floating_adhkar`; warm notification route forwarding | Native bridge |
| `android/app/src/main/kotlin/com/example/mujahid/AdhkarReminderReceiver.kt` | AlarmManager scheduler, boot restore, notification delivery/tap intents | Native reminders |
| `android/app/src/main/java/com/example/mujahid/AdhkarTimePlanner.java` | Pure wall-clock next-time/active-window calculations | Native scheduling logic |
| `android/app/src/test/java/com/example/mujahid/AdhkarTimePlannerCheck.java` | JVM checks for planner boundaries | Native scheduler test |
| `android/app/src/main/kotlin/com/example/mujahid/FloatingDhikrService.kt` | Overlay foreground service, drag/hide/double-tap, periodic text, notification | Native floating surface |
| `android/app/src/main/kotlin/com/example/mujahid/PrayerNextNotification.kt` | Prayer ongoing notification includes an "الأذكار" action to `/adhkar` | Cross-feature route link |
| `android/app/src/main/AndroidManifest.xml` | Registers reminder receivers, overlay service, permissions (notifications, exact alarm, boot, overlay, foreground service) | Android manifest |
| `test/app/router/adhkar_routing_test.dart` | Route resolution tests for four Azkar routes | Tests |
| `test/core/database/adhkar_loader_test.dart` | 299-entry load, version no-op/reload tests | Tests |
| `test/core/notifications/adhkar_notification_scheduler_test.dart` | Channel args/permission behavior | Tests |
| `test/features/adhkar/adhkar_categories_page_test.dart` | Category page total/list test | Tests |
| `test/features/adhkar/adhkar_completion_store_test.dart` | 24h persistence/expiry tests | Tests |
| `test/features/adhkar/adhkar_dhikr_font_test.dart` | Hafs font rendering test | Tests |
| `test/features/adhkar/adhkar_flow_test.dart` | Auto-advance and persisted check mark widget tests | Tests |
| `test/features/adhkar/adhkar_schedule_controls_test.dart` | Settings controls widget test | Tests |
| `test/features/adhkar/adhkar_schedule_store_test.dart` | Schedule load/persist/rollback/format tests (contains stale default assertion) | Tests |
| `test/features/adhkar/adhkar_session_controller_test.dart` | Tap/completion/resume/reset tests | Tests |
| `test/features/adhkar/data/drift_adhkar_repository_test.dart` | Repository grouping/mapping tests (contains stale 302/41 assertions) | Tests |
| `test/features/adhkar/adhkar_test_support.dart` | In-memory loader/repository test harness | Test support |
| `test/features/settings/presentation/settings_page_test.dart` | Settings Notification Center contains Azkar controls | Integration tests |

Placeholder files (`FOLDER_NOTE.txt`) exist in `lib/features/adhkar/data/{local,models,remote,repositories}`, `domain/{entities,repositories,use_cases}`, `presentation/{pages,state,widgets}`. No use-case files, remote sources, or model files exist there.

## 6. Data flow

### Content Source → Loading → State Management → UI

```text
assets/data/adhkar.json (bundled 299 entries / 14 categories)
  └─ main.dart _initializeApp()
      ├─ AdhkarScheduleStore.load() → AdhkarNotificationScheduler.apply()
      ├─ Firebase.initializeApp(...) + Firestore settings
      └─ AdhkarLoader(database: AppDatabase.instance).loadIfNeeded()
          ├─ select local_metadata where key = 'adhkar_content_version'
          ├─ if stored == 6 → return false (no-op)
          └─ else read JSON via rootBundle.loadString
              ├─ parse list of objects; validate id/category/text/source/repeatCount/virtue
              └─ transaction:
                  ├─ delete all from `adhkar`
                  ├─ batch.insertAll 299 AdhkarCompanion rows
                  └─ upsert local_metadata ['adhkar_content_version' = '6']
  └─ AdhkarCompletionStore.instance.load()
      └─ SharedPreferences 'adhkar_completed_at_v1' → restore non-expired marks

User opens /adhkar
  └─ AdhkarCategoriesPage.initState: repository.getCategories()
      └─ DriftAdhkarRepository: select all adhkar rows
          ├─ group by category, sort categories via hardcoded order
          ├─ sort each category by trailing numeric ID suffix
          ├─ map rows → Dhikr/AdhkarCategory (derived title/session labels)
          └─ FutureBuilder → AdhkarCategoryCard list + total/count header
              └─ tap card: AdhkarSessionStore.ensureActive(category)
                  └─ context.go('/adhkar/:slug')
                      └─ AdhkarSessionPage: getCategory(slug) → sessionFor(category)
                          ├─ AnimatedBuilder listens controller + completionStore
                          └─ renders progress, tiles, footer
```

### User Interaction → Business Logic → Database/Storage → Updated UI

#### Tap counter / complete dhikr

```text
User taps AdhkarCounterDial
  └─ HapticFeedback.lightImpact()
  └─ _handleTap(controller) (ignores if _advancing)
      └─ controller.tap()
          ├─ if finished or current dhikr complete → AdhkarTapResult.ignored
          ├─ increment counts[currentIndex]
          ├─ if target reached → onDhikrCompleted(dhikr)
          │    └─ AdhkarCompletionStore.markCompleted(dhikr.id)
          │        ├─ _completedAt[id] = DateTime.now()
          │        ├─ unawaited _persist() → SharedPreferences 'adhkar_completed_at_v1'
          │        └─ notifyListeners()
          ├─ notifyListeners() → AnimatedBuilder rebuilds counter/progress
          ├─ if all dhikrs complete:
          │    ├─ _finished = true; _finishedAt = now
          │    ├─ onSessionCompleted(session)
          │    │    └─ RecordRoutineCompletion.adhkarSession(...)
          │    │        └─ Drift routine_events.insertOnConflictUpdate(
          │    │             id=adhkar:<categoryId>:<startedAt micros>,
          │    │             activityType='adhkar', activityKey=slug,
          │    │             occurredAt=now, durationSeconds=elapsed, count=null)
          │    ├─ notifyListeners()
          │    └─ return sessionCompleted
          └─ return counted / dhikrCompleted / sessionCompleted
      ├─ if dhikrCompleted → delay 800ms → go next incomplete or completion
      └─ if sessionCompleted → delay 950ms → go completion page
```

#### 24-hour expiry / resume

```text
App resumes (MujahidApp.didChangeAppLifecycleState)
  ├─ AdhkarCompletionStore.purgeExpired()
  │    ├─ remove entries where now - completedAt >= 24h
  │    └─ if changed: unawaited persist + notifyListeners
  │         └─ AdhkarSessionStore._resetExpiredCompletions()
  │              └─ for active sessions: controller.resetDhikr(i) for expired marks
  └─ if AdhkarScheduleStore.isLoaded:
       unawaited AdhkarNotificationScheduler.apply(schedule)

Lazy expiry on read:
  isCompleted(id) → if expired: remove, unawaited persist, scheduleMicrotask notify → false
```

#### Completion page restart

```text
User taps "العودة إلى الأذكار" on AdhkarCompletionPage
  └─ AdhkarSessionStore.startFresh(category)
      └─ creates new AdhkarSessionController (counts all 0, startedAt now)
  └─ context.go('/adhkar')
      └─ categories page; completion marks in SharedPreferences remain until 24h expiry
```

#### Notification settings and delivery

```text
Settings page opens Notification Center
  └─ AdhkarScheduleStore.instance.load() (async; restores defaults then prefs)
  └─ AdhkarScheduleControls builds switches/times from store

User changes switch/time/density
  └─ AdhkarScheduleStore._change(change, requestPermission)
      ├─ captures previous snapshot, applies change in memory
      ├─ rejects equal start/end with error
      ├─ _busy = true; notify
      ├─ _persist() → SharedPreferences 'adhkar_schedule_v1'
      ├─ onScheduleChanged(requestPermission) → AdhkarNotificationScheduler.apply(store)
      │    ├─ active = store.enabled || store.generalEnabled
      │    ├─ non-Android: return unless active && requestPermission (throws)
      │    ├─ allowed = RoutineNotificationScheduler.areNotificationsEnabled()
      │    ├─ if active && !allowed && requestPermission:
      │    │    request Android notification permission
      │    │    if denied → throw → store rolls back prefs and reapplies
      │    └─ if Android: MethodChannel invokes 'configure' with
      │         enabled=store.enabled && allowed,
      │         generalEnabled=store.generalEnabled && allowed,
      │         morningTime, eveningTime, startTime, endTime, intervalMinutes
      └─ on failure: restore previous, persist previous, reapply(false), set error
      └─ finally _busy=false; notify

Android MainActivity 'configure'
  └─ AdhkarReminderScheduler.configure(context, values)
      ├─ stores signature + settings in SharedPreferences 'adhkar_native_schedule'
      ├─ validates times HH:mm and interval 10/30/90
      └─ restore(): cancels/clears 3 pending alarms/notifications, schedules next:
           kind 0 morning, kind 1 evening (daily at configured time),
           kind 2 general (next active-window interval 06:00–22:00 by default)
  └─ FloatingDhikrService.syncGeneralSchedule(...) only updates if service active

Alarm fires → AdhkarReminderReceiver.onReceive → deliver(kind)
  ├─ scheduleNext(kind)
  ├─ general only: skip if outside start/end active window
  ├─ check notifications enabled; create channel 'adhkar_reminders_v1'
  ├─ morning/evening fixed title/body; general picks random from 6 hardcoded strings
  └─ notification tap PendingIntent → MainActivity with
       extra adhkarNotificationRoute = /adhkar/morning | /adhkar/evening | /adhkar
       ├─ cold: getNotificationRoute → /splash?returnTo=... → route
       └─ warm: onNewIntent → openNotificationRoute → MujahidApp._openAdhkarRoute
```

#### Floating overlay (dormant flow)

```text
(No current screen constructs FloatingAdhkarPanel, so this flow is not reachable through UI.)
FloatingAdhkarPanel (if mounted)
  ├─ hasOverlayPermission / isRunning via MethodChannel com.example.mujahid/floating_adhkar
  ├─ requestOverlayPermission → Android overlay settings
  ├─ start requires generalEnabled (auto-enables it if off)
  │    └─ sends 8 hardcoded floatingDailyAdhkar strings as JSON items
  │    └─ Android starts FloatingDhikrService foreground service
  └─ stop sends ACTION_STOP
FloatingDhikrService (if started):
  ├─ checks overlay permission + generalEnabled
  ├─ shows draggable overlay text for 15s, cycles every interval from prefs
  ├─ double tap hides/removes window; close button/notification action stops service
  └─ native notification channel 'floating_dhikr' with ongoing notification
```

## 7. Dependencies

### Shared components and utilities

- `lib/shared/widgets/app_page_chrome.dart`: `AppPageScaffold`, `AppTopBar`, `AppCard`, `AppIconTile`, `AppPrimaryButton`, `AppOutlineButton`, `AppPageColors` — used by all Azkar screens/settings card controls.
- `lib/shared/widgets/hafs_text.dart` and `lib/app/theme/mujahid_fonts.dart`: Hafs font rendering with `IBMPlexSansArabic` fallback; Arabic comma/semicolon rendered with UI font to avoid Quranic rosette glyphs in Hafs.
- `lib/shared/utils/arabic_digits.dart`, `arabic_text_formatters.dart`, `lib/features/adhkar/presentation/utils/adhkar_formatters.dart`: Arabic numerals, sukun normalization, plural labels.
- `lib/shared/widgets/worship_background.dart`, `worship_palette.dart`, `worship_skyline.dart` mention Azkar in comments but are **not imported** by the current Azkar screens; Azkar uses `AppPageColors`/`AppPageScaffold` instead.
- `lib/core/database/app_database.dart`, `app_database.g.dart`: shared Drift DB also used by Quran, Hadith? (Hadith uses SQLite asset separately), Routine. Azkar relies on `adhkar`, `local_metadata`, and indirectly `routine_events`.
- `lib/core/database/adhkar_loader.dart`: core bootstrap loader, separate from feature folder.
- `lib/core/notifications/adhkar_notification_scheduler.dart`: uses `RoutineNotificationScheduler.instance.areNotificationsEnabled()` (Intelligent Reminders feature) for permission check, plus `flutter_local_notifications`.
- `lib/app/mujahid_app.dart`, `lib/main.dart`, router: app-level lifecycle, routing, notification route handling.

### Shared models/database services

- Share `AppDatabase.instance` (single SQLite file `mujahid.sqlite`), `LocalMetadata` table, and `RoutineEvents` table with other features; no shared Azkar progress model beyond `RecordRoutineCompletion` event writing.
- `AdhkarRepositoryProvider` is an Azkar-specific locator with test override; no dependency-injection container.
- `AppPageColors`/`AppPageScaffold` and fonts are shared with other feature pages; `AppPageChrome` styling is shared but not a data dependency.

### Connections to other Wird/Mujahid features

- **Home (`features/home`)**: Services grid has `(title: 'الأذكار', route: AppRoutes.adhkar)` navigated via `context.go`; home cards use `AppAssets.adhkarPattern` background image decoratively. Azkar has back-to-home fallback when categories page cannot pop.
- **Settings (`features/settings`)**: Notification Center embeds `AdhkarScheduleControls`; calls `AdhkarScheduleStore.instance.load()` in initState (not awaited); no other Azkar settings exist.
- **Intelligent Reminders / "مجاهد يتعلم روتيني" (`features/intelligent_reminders`)**:
  - on full Azkar session completion, `AdhkarSessionStore` calls `RecordRoutineCompletion.adhkarSession` → `DriftRoutineEventRepository` writes `routine_events` with type `adhkar`, key category slug, duration;
  - `GetRoutinePatterns`/`LearnRoutinePatterns` read `routine_events` to learn routine patterns; `RefreshRoutineReminders` uses them when enabled;
  - no direct refresh of routine reminders is triggered by Azkar completion; refresh currently occurs at app startup and when the user enables routine reminders in settings;
  - `AdhkarNotificationScheduler` borrows `RoutineNotificationScheduler.instance.areNotificationsEnabled()` for its Android notification permission check, coupling the notification paths;
  - routine recording in `AdhkarSessionStore` is fire-and-forget with no error handling.
- **Quran (`features/quran`)**: separate content, progress, and routine event (`quranSession`); shares Drift DB, Hafs font, shared UI, and routine event repository, but no direct Azkar state/content link. Both can write `RoutineEvents`.
- **Good Deeds / Tasbih (`features/good_deeds`)**: separate custom tasbih controller and routine event (`tasbihSession`); no data sharing with Azkar; both use shared UI/fonts and routine repository.
- **Authenticated app shell / Auth**: Azkar content and progress require no Firebase user data, but the global router requires Firebase Auth once Firebase is initialized and redirects unauthenticated users to `/login`; Azkar progress is not scoped by uid and survives account sign-out on the device.
- **Prayer Android notification**: `PrayerNextNotification` includes an "الأذكار" action routing to `/adhkar`; no prayer data is written into Azkar and no Azkar data is written into Prayer.
- **Firebase/Firestore**: not used for Azkar. No Azkar rules in `firestore.rules`, no Azkar functions in `functions/`, no backend aggregation.

## 8. Issues and limitations

### Confirmed issues, defects, and mismatches

1. **Live content count contradicts the task premise, license, backup, and several tests.**
   - Current `assets/data/adhkar.json` has **299 entries / 14 categories**; `test/core/database/adhkar_loader_test.dart` and `adhkar_categories_page_test.dart` expect 299/14 and pass against current data.
   - `PLAN.md` still says 49 records; commit `6af5883` had 49/7; `LICENSE_ADHKAR.md` says 302/14 and mentions `ap-5` though `ap-5` is absent from current data; `adhkar.bak.json` has 318/14.
   - `test/features/adhkar/data/drift_adhkar_repository_test.dart` expects total 302 and morning 41 (current morning is 22); `test/core/database/app_database_migration_test.dart` expects 302. These are stale assertions that do not match the current fixture.

2. **Session progress is not persisted, despite UI claiming it is saved.**
   - Counts, current index, `startedAt`, and finished state live only in `AdhkarSessionStore`'s in-memory map. Process death or app restart clears partial progress and completion stats.
   - `AdhkarSessionPage` footer says "جلستك محفوظة: تابع من حيث توقفت." and `AdhkarDhikrPage` says "يمكنك الخروج: جلستك وتقدمك محفوظان." This is only true while the process stays alive for the same session; only the 24-hour dhikr check marks survive restart.

3. **Completion page and routes are not guarded by session state.**
   - `/adhkar/:categoryId/complete` is directly routable (tested as a direct route) and `AdhkarCompletionPage` renders "أتممت..." using `sessionFor(category)` without checking `controller.isFinished`.
   - Opening it directly or after process restart shows completion UI with zero completed dhikrs/zero taps and a fabricated minimum 1-minute session time.
   - Completion statistics use only current in-memory controller values, not persisted completion records; persisted 24h marks can make the session list show completed dhikrs while the completion page counts differ.

4. **`virtue` is loaded and stored but never shown; estimated minutes are unused.**
   - 29 entries have non-null `virtue`, mapped into `Dhikr.virtue`; no UI widget reads it. `Dhikr.estimatedMinutes` and `AdhkarCategory.estimatedMinutes` are computed but unused. The JSON `note` field is explicitly dropped.
   - No `title` is stored; derived titles from first clauses can be awkward, duplicated (multiple entries share a derived title in several categories), and 3 entries fall back to numbered titles. No religious text is shown as a title unless it comes from the first clause heuristic.

5. **ID-suffix sorting reorders some curated content.**
   - `DriftAdhkarRepository._toCategory` sorts dhikrs by trailing numeric suffix only, ignoring ID prefix and JSON order. In `أذكار النوم` (`s-*` and `n-*` IDs), `n-005` is placed between `s-5` and `s-6`, unlike the JSON/curated order. Future categories with mixed prefixes could similarly reorder.
   - `_categoryOrder` and `_slug` are hardcoded 14-name lists/switch cases. Unknown categories get raw-name slugs and appended order with comparator ties; adding content category names requires code changes to preserve intended order/routes.

6. **24-hour completion retention is a sliding timer, not a daily/session-based state.**
   - Check marks persist for exactly 24 hours from completion timestamp in device SharedPreferences, keyed only by dhikr ID; they are not per-day, per-wird, or per-user, and never sync to Firebase.
   - A morning dhikr completed at 8 AM remains marked until 8 AM next day; there is no explicit reset action in UI (`AdhkarCompletionStore.clear()` is not exposed). Expiry while app is open depends on lazy reads or app resume.
   - `AdhkarCompletionStore.isCompleted()` mutates state and schedules a microtask notification from a read path; persistence writes are unawaited.

7. **No user-scoping or cross-device persistence for completion/schedule.**
   - SharedPreferences keys `adhkar_completed_at_v1` and `adhkar_schedule_v1` are device-global, not keyed by signed-in uid; different accounts on one device share marks and schedule. There is no Firestore/Cloud sync, export, or backup. Firestore is not used by Azkar at all.

8. **Floating adhkar is unreachable/dead code.**
   - `FloatingAdhkarPanel` is never instantiated in any screen, route, or test. The native `FloatingDhikrService`, Android overlay permission/foreground service setup, MethodChannel, and 8 hardcoded floating strings are present but no UI can trigger them in the current build.
   - If mounted, its frequency label only maps 360/180/60/15/5-minute values while `AdhkarScheduleStore` allows only 10/30/90, so it falls back to "كل ساعة" for every allowed value; its copy says a 15-second display every hour even when the configured interval is 10/30/90 minutes. It uses hardcoded strings rather than Drift categories and requires `generalEnabled` on.

9. **Schedule defaults and quiet-hours copy are inconsistent.**
   - Code default in `AdhkarScheduleStore`: morning `06:30`, evening `16:30`, general window `06:00`–`22:00`; native fallback uses evening `21:30`; `test/features/adhkar/adhkar_schedule_store_test.dart` expects `21:30` for the Dart default and is stale.
   - UI explanatory text says general notifications stop in quiet hours "من ١١ مساءً حتى ٧ صباحًا", but defaults and native active-window logic use 06:00–22:00; there is no UI to edit start/end times even though `store.setStartTime/setEndTime` and native `AdhkarTimePlanner` support them.
   - The master morning/evening switch sets both booleans; legacy partial state (`morningEnabled != eveningEnabled`) can exist from old prefs/tests, and the native config receives `enabled: store.enabled` (AND of both), disabling both alarms even though one legacy preference is true. The UI warning says one is active; native delivery does not honor an individual true side in that state.

10. **Notification permission/onboarding edge cases.**
    - Morning/evening defaults are enabled on first run; startup calls `apply(requestPermission: false)`. If Android notification permission is not granted, the native scheduler receives `enabled: false` without prompting while the UI switch still shows on. Changing times does not request permission; only toggling an enable switch passes `requestPermission: true`. A user can see "enabled" with no reminders until toggling/re-enabling.
    - Azkar notification controls are shown on all platforms, but scheduling is Android-only: non-Android active+requestPermission throws an Android-only error and rolls back; non-Android startup silently returns. The setting semantics differ by platform.

11. **Content load failure is silent and looks like empty content.**
    - `main.dart` catches `AdhkarLoader` exceptions and only calls `debugPrint`; the app continues. `AdhkarLoader` parse happens before the transaction, so old rows remain on parse failure, but on first run/empty DB the repository returns `[]` and the categories page renders "٠ أذكار في ٠ فئة" instead of an error state.
    - `loadIfNeeded` trusts the version marker alone: if the `adhkar` table is empty or partially wiped while `local_metadata` says version 6, it returns early and never repairs rows. Bumping `kAdhkarContentVersion` is manual and required for every JSON change.
    - JSON validation requires type correctness but allows empty strings, non-positive repeat counts, and arbitrary categories; no duplicate IDs beyond primary-key insert failure; unknown fields silently ignored.

12. **Repository/database inefficiency and hardcoded category metadata.**
    - Every page calls `getCategory` or `getCategories`, which reads all rows and maps all categories in memory; `getCategory` re-runs `getCategories` for every lookup. No indexes (other than PK) or query filters are used, and there are no streams/caching. Large content (299 rows) is small enough today but scales linearly per screen.
    - Category subtitles, labels, completion note, slug switch, icon switch, and display order are hardcoded in Dart, not data-driven. Upstream attribution/license text is stale relative to the asset.

13. **Routine event write is fire-and-forget and does not refresh routine reminders.**
    - `AdhkarSessionStore` invokes `_routineRecorder.adhkarSession(...)` without `await` or error handling; a DB failure yields an unhandled future error and silently loses the routine event while the completion screen still shows success.
    - Full session completion does not call `RefreshRoutineReminders`; new routine events only affect reminders on later startup/enable refresh. This means "مجاهد يتعلم روتيني" does not immediately reflect the just-completed Azkar session.

14. **Session controllers are never disposed.**
    - `AdhkarSessionStore` keeps a singleton `Map<String, AdhkarSessionController>` and a parallel category map; `startFresh` overwrites a map entry without disposing the old controller, and `reset`/session expiry only mutate state. In practice this is bounded by the 14 category slugs, but it is an unbounded-by-lifecycle memory/listener-retention pattern if categories grow or sessions are recreated frequently.

15. **No favorites, search, history, custom tasks, or content management.**
    - No favorites, search, bookmarks, per-day completion history, streak, audio, translations, user notes, custom dhikr, add/edit/delete, or content update UI exists. Only copy/share, fixed counters, 24h check marks, and notification preferences are implemented.

16. **No localization and hardcoded Arabic UI/business strings.**
    - All labels, pluralization, errors, notification texts, and category-derived strings are hardcoded Arabic in Dart/Kotlin; no ARB/localization files. The app runs with `Locale('ar', 'EG')` and RTL directionality in `MujahidApp`, but strings are not externalized.

17. **Test coverage gaps and stale tests.**
    - Existing tests cover loader, routing, categories page, completion store, session controller, flow auto-advance/persisted check, format/font, schedule store/controls, notification channel args, and JVM time planner. There are no content/interaction widget tests for the completion page, pause sheet, legacy partial-schedule native integration, floating panel, or actual notification tap route handling; there is no test for loader failure/empty recovery, no test asserting the desired guard when deep-linking `/adhkar/:categoryId/complete`, and no test for routine event write failure. A routing test does confirm that the unguarded completion route opens the completion screen. There are no Android unit/instrumented tests for `AdhkarReminderReceiver`, `MainActivity` channel handlers, or `FloatingDhikrService` (only the pure `AdhkarTimePlanner` JVM test exists).
    - As noted, `drift_adhkar_repository_test.dart` (302 total, 41 morning), `app_database_migration_test.dart` (302 rows), and `adhkar_schedule_store_test.dart` (21:30 evening default) contain assertions inconsistent with current code/data and will fail against the current fixture until updated.

### Recommendations (not implemented behavior)

- Decide the desired content source of truth and reconcile the numbers: update `LICENSE_ADHKAR.md`, `PLAN.md`, tests, and backup/asset strategy; remove or clearly mark `adhkar.bak.json`; consider adding an asset schema version or content hash and verifying row count on load, with a retry/error surface instead of an empty list.
- Persist session progress (current index/counts/timestamps or at least per-dhikr counts) if the UI claims "session saved", or change the copy to state that only completion marks persist. If per-day Azkar tracking is desired, design explicit date-keyed completion storage rather than 24-hour sliding marks.
- Guard `/adhkar/:categoryId/complete` so it only renders success when the session is actually finished (or clearly show a resume empty state), and make completion stats use consistent session/completion sources.
- Surface `virtue` and optional notes in the reader/list if the content is maintained; expose `estimatedMinutes` or remove unused fields. Replace derived titles with explicit title metadata or improve deterministic title generation and test it.
- Sort dhikrs by explicit JSON/order metadata or a composite key (prefix/numeric) rather than trailing numeric suffix only; make category metadata/slug/order configurable or data-driven and test unknown-category behavior.
- Decide whether morning/evening reminders default on before permission; request notification permission explicitly before enabling defaults or show a "permission needed" state. Align quiet-hours copy with actual 06:00–22:00 defaults or expose start/end pickers; resolve the `16:30` vs `21:30` default inconsistency; define legacy partial schedule behavior (honor individual booleans or migrate them explicitly).
- Wire `FloatingAdhkarPanel` into an actual settings/feature entry if the floating overlay is intended, or remove dormant UI/native code; fix frequency labels and source its items from Drift/content rather than 8 hardcoded strings.
- Make routine event recording awaited or error-safe and trigger routine reminder refresh after new events if immediate adaptation is desired.
- Consider local caching/streams or a repository query filtered by category if content grows; add DB indexes/order columns if SQL sorting is needed.
- Add tests for completion page guard, restart behavior, session persistence expectations, loader failure/empty table recovery, notification tap routing, floating panel (if retained), and update stale tests/content counts.
- Externalize Arabic strings if multi-language support is planned; until then, documenting hardcoded Arabic as an explicit limitation is important.
