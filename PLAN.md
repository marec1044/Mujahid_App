# Mujahid Release Pass

## Summary

Verify every completed feature first, repair regressions, then finish the remaining delivery work locally without pushing to `master`.

## Context

- Quran now uses the real `QuranPage`, with local assets under `assets/quran/`.
- Hadith uses a curated SQLite asset, search fallback, pagination, and detail navigation.
- Prayer adherence is local-first and attempts to mirror the active day into Journey and the 30-day Challenge.
- Journey history and replacement flows were already changed and have focused tests.
- Adhkar currently contains 49 records; its loader/repository and category UI are already in place.
- Settings, tasbih preference, and intelligent-reminder UI need release-level verification.

## System Impact

The local SQLite asset and its provider are the source of truth for hadith count/search. Prayer completion remains local in `PrayerTracker`, while active Journey/Challenge repositories receive derived updates. UI changes must preserve existing router and bottom-navigation ownership.

## Approach

1. Run the full Flutter test suite and analyzer; fix failures caused by the current local changes.
2. Add missing coverage for hadith asset/search/navigation, prayer tracking/sync, settings logout loading, and tasbih preference where practical.
3. Finish the remaining user-facing gaps, prioritizing adhkar content/UI, tasbih presentation, intelligent-reminder affordances, and settings polish.
4. Re-run focused tests, full tests, analyzer, and inspect the final local diff. Do not push.

## Changes

- `test/` - extend regression coverage for completed flows and newly finished behaviors.
- `lib/features/adhkar/` and `assets/data/adhkar.json` - increase curated adhkar content and keep category/session presentation coherent.
- `lib/features/good_deeds/` - preserve and clarify preferred tasbih mode.
- `lib/features/intelligent_reminders/` - ensure the whole routine tile and explanation flow are discoverable and tappable.
- `lib/features/settings/` - keep account, appearance, reminder, and destructive logout states production-ready.

## Verification

- `flutter test`
- `flutter analyze`
- Focused feature test commands for Quran, Hadith, Prayer/Journey/Challenge, Adhkar, Good Deeds, Settings, and Intelligent Reminders.
- Confirm the hadith asset count/size and no `git push` is performed.

---

# Settings notification controls — current requested plan

Status: approved for implementation. User chose editable 06:00–22:00 general hours, one combined morning/evening toggle with separate times, and Android-only scope for this release. Preserve existing release work above and all uncommitted changes.

## Summary
Add the missing 12px section gap, remove the adhkar count summary, and provide working general dhikr reminders and scheduled morning/evening reminders. Reuse existing state and platform capabilities without conflating them with learned routine reminders.

## Context
- `settings_page.dart` omits the spacer before `_NotificationsCenter`. `_load()` reads category item counts solely for the unwanted summary.
- The current JSON really has 41 morning records and 8 evening records. Repository grouping preserves those categories; these numbers are neither repetitions nor notification totals. Content completeness is a separate editorial issue, not fixed by hiding the summary.
- `AdhkarScheduleControls` already exposes two switches and two time pickers. `AdhkarScheduleStore` persists them under `adhkar_schedule_v1`, defaulting to enabled at 06:30 and 21:30. No scheduler consumes this state; the controls also lack a listener to rebuild on changes.
- Routine notifications are a distinct learned-pattern feature, capped at three daily. No general random dhikr frequency system was found.

## System impact and approach
Keep `AdhkarScheduleStore` authoritative for morning/evening preferences and migrate existing saved values. Add one persisted general-reminder configuration (enabled, frequency, active hours). Platform scheduled requests are derived state, rebuilt idempotently from settings; UI must distinguish saved preference, permission denial, and scheduling failure. Do not duplicate preferences in widgets or repurpose learned routine limits.

General frequency proposal: rare 90 minutes, normal 30 minutes, frequent 10 minutes. Randomize eligible dhikr content, not the selected interval; avoid immediate repeats and occasion-specific texts. General reminders start disabled. Keep last selected times/frequency when disabled. If a combined morning/evening switch is chosen, preserve legacy individual enablement during explicit migration rather than silently activating an old disabled category.

## Changes
1. `lib/features/settings/presentation/pages/settings_page.dart`: add standard 12px gap; delete count summary and its catalog query/imports; present general reminders and morning/evening controls with consistent spacing. Preserve prayer, Quran, and learned routine settings.
2. `lib/features/adhkar/presentation/widgets/adhkar_schedule_controls.dart`: listen to state, show appropriate switch layout after user choice, expose separate times only when enabled, and reflect pending/error/permission states. Correct Arabic heading to «أذكار الصباح والمساء».
3. `lib/features/adhkar/presentation/state/adhkar_schedule_store.dart`: validated times, safe persisted migration, observable load/save failures, awaitable changes. Add a dedicated general settings model/store with enum frequency rather than free-form minutes.
4. New adhkar reminder planner and coordinator: deterministic clock/random injection for tests; curated eligible existing content references; daily morning/evening requests; general schedule from active hours/frequency. Cancel obsolete requests on disable/time/frequency changes, serialize updates, and prevent duplicate schedules.
5. `lib/core/notifications/`: introduce dedicated adhkar scheduling gateway and exclusive channels/IDs after auditing existing ranges. Share initialization/permission and notification-tap dispatch where required rather than allowing separate plugin initialization to overwrite callbacks. Never cancel other features' notifications. Taps open the corresponding category or dhikr through existing routes.
6. `lib/main.dart`, `lib/app/mujahid_app.dart`, relevant Android/iOS integration: load and reconcile after bootstrap, resume, permission/timezone changes, and device reboot using supported platform mechanisms. Request permission on explicit activation; handle refusal without falsely reporting delivery enabled.
7. Verify platform delivery design before implementation: use native scheduling, not foreground Dart timers; document approximate delivery under power management. Audit installed plugin/platform limits and total pending budget across all notification features. Frequent random delivery must have a tested replenishment strategy while closed; do not rely only on app reopening or silently truncate a finite schedule. If iOS cannot meet the selected cadence reliably with local scheduling, settle platform scope/delivery tradeoff explicitly before claiming parity.

## Verification
- Widget tests: 12px gap, absent counts, immediate switch/time updates, disabled controls, RTL/small-screen layout, loading and denied permission.
- Store tests: existing preferences migrate intact, reload retains values, invalid times fall back safely, save errors surface, quick repeated changes settle correctly.
- Planner/gateway tests: 10/30/90-minute cadence, active-hour boundaries and midnight, no adjacent repeated content, timezone changes, independent morning/evening times, idempotence, cancellation isolation, pending-budget and replenishment behavior.
- Device checks: permission denial/regrant, app closed, reboot, time change, tapping notifications, no accidental prayer/Quran/routine cancellation.
- Run focused settings/adhkar/notification tests and `flutter analyze`; broaden testing if shared initialization/routing changes.

## Approved product choices
- General active hours: 06:00–22:00 by default, user adjustable.
- Morning/evening: one combined toggle with two independent times.
- Android only for this release; iOS general delivery is deferred explicitly by the user. Native self-rescheduling alarms avoid a finite pending-notification horizon.

## Implementation and verification (2026-12-19)
- Implemented spacing/count removal, observable combined morning/evening controls, general frequency and active hours, persisted settings with validation and rollback.
- Android uses three owned alarms (morning/evening/general), selects from six short general dhikrs at delivery without adjacent repeats, and schedules each successor. Alarm IDs/channels are isolated from prayer/Quran/routine features. Startup/resume reconciles settings; native reboot/time-change receivers restore alarms. Notification taps open the appropriate adhkar screen.
- Delivery is approximate under Android battery management. Force-stop suppresses delivery until the app is reopened; reconciliation restores alarms without postponing a saved future due time.
- 30 targeted Flutter tests passed (settings, schedule store/controls, notification gateway, adhkar routes). `flutter analyze --no-pub`: no issues. `git diff --check`: clean.
- No Android device connected; actual background delivery/reboot/permission behavior remains a device verification item. JVM planner checks cover cadence, window boundaries, overnight windows, and daily rollover; native compile status recorded below when complete.

- JVM planner checks passed using `javac` and `java`, including preserving a future due time and choosing the next opening for a short active window. Legacy valid time strings normalize to HH:mm before native scheduling.
