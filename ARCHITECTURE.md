# Mujahid app structure

The project follows feature-first Clean Architecture. Each feature owns its UI, use cases, domain contracts, and data implementation. Shared code belongs in `lib/core` or `lib/shared`; feature code must not import another feature's `data` or `presentation` layer.

```text
lib/
  app/                       App shell, routes, separate light/dark themes and state
  core/                      Firebase, storage, notifications and utilities
  shared/                    Reusable widgets and cross-feature value objects
  features/
    <feature>/
      data/                   Models, local/remote sources, repository adapters
      domain/                 Entities, repository contracts, use cases
      presentation/           Pages, widgets and feature state
```

## Feature folders from the team plan

| Folder | Phase | Scope |
| --- | --- | --- |
| `prayer` | 1 | Prayer times, adhan, qibla, pre-prayer reminders, prayer history, after-prayer adhkar |
| `quran` | 1 | Trusted complete Quran text, search, bookmarks, last-read position, recitation and khatma |
| `adhkar` | 1 | Categories, sourced remembrance text and tap counter |
| `journey` | 1 | Private personal goals and progress; never a public ranking |
| `challenge` | 1 | 30-day personal challenge, daily tasks, completion and encouragement |
| `privacy` | 1 | Local-first personal data, consent, permissions, export/delete flows and detection controls |
| `smart_detection` | 2 | Explicitly opt-in on-device music detection; no saved audio or song list |
| `intelligent_reminders` | 2 | User-controlled routine insights and limited notifications |
| `ai_assistant` | 2 | Retrieval from trusted sources, citations, question routing and cautious religious answers |
| `good_deeds` | 2 | Nearby opportunities, opportunity details, participation tracking and the daily misbaha counter |

Phase 3 ideas in the PDF (such as Ramadan, family plans and extra integrations) are intentionally not treated as phase 1/2 commitments.

## Added feature: صحبة الفجر

`fajr_companions` is an additional, opt-in feature beyond the PDF's first two phase commitments. It supports private invitation-only circles, a gentle Fajr reminder, and an optional daily check-in. The user chooses whether each check-in is visible to them alone or to their circle. There are no public groups, leaderboards, punishments, or automatic reports when someone misses Fajr. It uses the prayer schedule from `prayer`, notification delivery from `core/notifications`, and Firebase-backed membership/invites/check-ins through its own data layer after project configuration.

## Added feature: السبحة

The misbaha lives in `features/good_deeds` and is exposed at `/good-deeds`. It works only with the dhikr the user writes: they enter the remembrance, choose a target (33, 100, 1000 or unlimited), then count it. A toggle at the top left switches between two looks that share the same count: a curved bead strand with a circular tap ring, or a digital electronic counter styled like a brown handheld device with a light rim, a cream six-digit LCD and one large cream press button. An unlimited session keeps counting without ever completing, and the count is never clipped on restore. A save action stores the current dhikr, count and target in a dated history log (`good_deeds_tasbih_history_v1`), opened from the history button in the top bar; entries are grouped by day and can be cleared. The dhikr and its progress are kept on the device so the user can leave and come back. The screen reuses the shared worship background, skyline, palette and ornaments so it looks the same as the adhkar screens.

## Team boundaries

See `TEAM_OWNERSHIP.md`. Teammates have exclusive layer folders, so mobile, AI, maps/security and backend contributors can work in the same feature without editing the same files. Cross-layer changes go through domain contracts; cross-feature communication uses `shared`, never a direct import of another feature's internals.

## Assets

- `assets/fonts/Cairo-Variable.ttf`: bundled Cairo variable font (OFL).
- `assets/images/common/`: shared brand and empty-state artwork.
- `assets/images/features/<feature>/`: images owned by one feature.
- `assets/icons/` and `assets/animations/`: shared icons and motion assets.

Keep feature-specific images in that feature's asset subfolder and add that directory to `pubspec.yaml` when needed.

## Firebase boundary

Feature domain layers define repository interfaces. Firebase SDK calls stay in each feature's `data/remote` and `data/repositories`, with app-wide initialization/configuration isolated in `lib/core/firebase`. Do not put Firebase imports in widgets or domain entities. Configure the real project with `flutterfire configure` before initializing Firebase; the generated options and platform identifiers must come from the team's Firebase project.
