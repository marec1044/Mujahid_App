# Quran — Offline Data Layer (developer guide)

This folder owns the **offline Quran data foundation**. It is not a UI feature:
`QuranDemoWidget` exists only as a smoke test. Build new screens against
`QuranRepository`; do not read the Drift tables or the JSON asset directly.

## Quick start

```dart
import 'package:mujahid/core/database/app_database.dart';
import 'package:mujahid/features/quran/data/repositories/drift_quran_repository.dart';
import 'package:mujahid/features/quran/domain/repositories/quran_repository.dart';

final QuranRepository quran = DriftQuranRepository(
  database: AppDatabase.instance,
);
```

The repository is stateless and cheap; one instance per screen/scope is fine.

## `QuranRepository` API

Defined in `lib/features/quran/domain/repositories/quran_repository.dart`.

| Method | Returns | Notes |
| --- | --- | --- |
| `Future<List<QuranSurah>> getSurahs()` | All 114 surahs | No explicit `ORDER BY` today. Sort by `QuranSurah.number` if the screen needs Mushaf order. |
| `Future<QuranSurah?> getSurah(int number)` | One surah | 1-based number; returns `null` when unknown. |
| `Future<List<QuranAyah>> getAyahs(int surahNumber, {int? limit})` | Ayahs of one surah | Ordered by ayah number **ascending**. `limit` is applied after ordering and must be non-negative; unknown surah → empty list. |

Entities (same folder):

- `QuranSurah`: `number` (1–114), `name` (Arabic), `type` (`meccan`/`medinan`).
- `QuranAyah`: `surahNumber`, `number`, `text` (verbatim Uthmani), `page?`,
  `juz?`, `rubId?`, `sajda`.

Text is the canonical Arabic string; do not normalize or reshape it. RTL
layout/font choice is the screen's responsibility.

## Sources & licences

The bundled Quran text (`assets/data/quran_uthmani.json`) is sourced from
[`risan/quran-json`](https://github.com/risan/quran-json), Uthmani script. The
navigation metadata (Mushaf page / juz / rubʿ al-Hizb) was specified with
[`gaitco/quran-database`](https://github.com/gaitco/quran-database) as the
reference; those columns are still `NULL` in the current import. Both projects
ultimately derive their Arabic text from **Tanzil's Uthmani text** (Tanzil
Project, <https://tanzil.net>).

### `risan/quran-json`

- Dataset licence, as found in `LICENSE.txt`: **Attribution-ShareAlike 4.0
  International (CC BY-SA 4.0)**,
  <https://github.com/risan/quran-json/blob/main/LICENSE.txt>.
- The `uthmani` script is Tanzil text. The project publishes these terms in
  `/manifest.json`; reproduced verbatim:

> Tanzil Quran Text. Copyright (C) 2007-2021 Tanzil Project. License: Creative
> Commons Attribution 3.0. This copy of the Quran text is carefully produced,
> highly verified and continuously monitored by a group of specialists in
> Tanzil Project. TERMS OF USE: Permission is granted to copy and distribute
> verbatim copies of this text, but CHANGING IT IS NOT ALLOWED. This Quran text
> can be used in any website or application, provided that its source (Tanzil
> Project) is clearly indicated, and a link is made to tanzil.net to enable
> users to keep track of changes. This copyright notice shall be included in
> all verbatim copies of the text, and shall be reproduced appropriately in all
> files derived from or containing substantial portion of this text. Please
> check updates at: http://tanzil.net/updates/

### `gaitco/quran-database`

- Repository licence, as found in `LICENSE`; reproduced verbatim:

> The MIT License (MIT)
>
> Copyright (c) 2021 Ghanem Artificial Intelligence Technology
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in
> all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
> FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
> IN THE SOFTWARE.

- Provenance, as found in `docs/provenance.md`: KFGQPC Madinah Mushaf →
  Tanzil Project → alquran.cloud (`quran-uthmani`) → this repository.
- Its `README.md` states: "The code and packaging in this repository are MIT
  licensed. The Quran text is in the public domain; individual translations
  remain under the terms set by their translators and publishers".

No screen displays this yet. A ready-to-display short string is in
`lib/features/quran/quran_attribution.dart` (`kQuranAttributionText`), with the
verbatim Tanzil notice in `kQuranTanzilNotice`.

## `QuranLoader` — how and when

`lib/core/database/quran_loader.dart`

- Source: `assets/data/quran_uthmani.json` (registered in `pubspec.yaml`).
- Runs in `lib/main.dart` → `_initializeApp()`, **after** `AdhkarLoader`, as
  part of `AppBootstrap.ready` (repositories/UI can rely on it before reads).
- `Future<bool> loadIfNeeded()` compares the stored version in `LocalMetadata`
  (`quran_content_version`) with `kQuranContentVersion`:
  - equal → no-op, returns `false` (normal repeat start);
  - different/missing → validates **114 surahs / 6,236 ayahs**, then deletes and
    inserts all Quran rows in one transaction and stores the version; returns
    `true`.
- The transaction touches only Quran tables, so Adhkar and other data survive.
- No network. The default reader uses `rootBundle`; tests inject a reader.
- On malformed JSON the loader throws `FormatException`; `main.dart` catches it,
  logs `Quran load failed`, and the app still starts (reads return empty).
- When the asset changes: bump `kQuranContentVersion` so existing installs
  re-import on next start.

## Schema (Drift v3)

`QuranSurahs`

| Column | Type | Key |
| --- | --- | --- |
| `number` | INTEGER | PK |
| `name` | TEXT | |
| `type` | TEXT | |

`QuranAyahs`

| Column | Type | Key / default |
| --- | --- | --- |
| `surah_id` | INTEGER | PK (with `number`) |
| `number` | INTEGER | PK (with `surah_id`) |
| `text` | TEXT | Dart field is `content` |
| `page` | INTEGER NULL | **currently always `NULL`** |
| `juz` | INTEGER NULL | **currently always `NULL`** |
| `rub_id` | INTEGER NULL | **currently always `NULL`** (rubʿ al-Hizb quarter) |
| `sajda` | BOOLEAN | default `false` |

The asset currently supplies text, surah names and types only. The navigation
metadata columns (`page`, `juz`, `rub_id`, `sajda`) are placeholders: the
loader writes `sajda = false` and leaves the other three `NULL`. When a verified
mapping is adopted, populate them in the loader and bump the content version —
no schema migration is needed because the columns already exist.

Database: `AppDatabase` (`lib/core/database/app_database.dart`), schema **v3**;
the v2 → v3 migration creates both Quran tables only.

## Building a new screen

Depend on the interface, not Drift:

```dart
class SurahAyahsView extends StatelessWidget {
  const SurahAyahsView({super.key, required this.repository, this.surah = 1});

  final QuranRepository repository;
  final int surah;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<QuranAyah>>(
      future: repository.getAyahs(surah),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('تعذّر تحميل الآيات'));
        }
        final ayahs = snapshot.data ?? const <QuranAyah>[];
        if (ayahs.isEmpty) {
          return const Center(child: Text('لا توجد آيات محمّلة'));
        }
        return Directionality(
          textDirection: TextDirection.rtl,
          child: ListView(
            children: [
              for (final ayah in ayahs)
                Text('${ayah.text} ﴿${ayah.number}﴾'),
            ],
          ),
        );
      },
    );
  }
}

// Composition in the route/page that owns the screen:
SurahAyahsView(
  repository: DriftQuranRepository(database: AppDatabase.instance),
  surah: 1,
);
```

Guidelines:

- Do not query `quran_surahs`/`quran_ayahs` from widgets; that couples UI to
  storage and bypasses the repository contract.
- Do not load the JSON asset in a screen; the loader already owns imports.
- Always handle loading, error and empty (empty means the import did not run
  or failed).
- For large lists use `ListView.builder` and slice with `getAyahs(surah)` or a
  page-specific repository query added later.

## Tests

- Data: `AppDatabase.inMemory()` + `QuranLoader(...).loadIfNeeded()` then
  `DriftQuranRepository(database: ...)`.
- Presentation: implement `QuranRepository` as a fake (see
  `test/features/quran/presentation/quran_demo_widget_test.dart`).
- Existing coverage: `test/features/quran/` and
  `test/core/database/app_database_migration_test.dart`.

## Extension points

Search, bookmarks, last-read, khatma, goals, notes, audio, translations and
Firebase sync belong above this layer (new repository methods/implementations
or a separate feature repository). Keep `QuranRepository` focused on local,
read-only bundled content.
