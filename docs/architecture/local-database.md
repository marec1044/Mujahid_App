# Local Database Architecture — Wird / Mujahid

Read-only technical audit of all on-device persistence in the current checkout (`HEAD 96d414f`, verified 2026-12-22). It documents what the code actually implements today, not an intended future design. Historical notes, stale documentation, and verified gaps are labelled separately.

The app does **not** have one unified local database. Persistence is split across:

1. **Drift/SQLite** — `<app documents>/mujahid.sqlite`, schema v4, six tables.
2. **A separate read-only SQLite asset** — `assets/data/hadith.sqlite`, copied on first use to `<app documents>/hadith_v4.sqlite` and opened with `sqlite3`, not Drift.
3. **Flutter `SharedPreferences`** — feature settings, progress maps/lists, and notification configuration.
4. **Android-native `SharedPreferences`** — background alarm/playback state, including a few direct reads/writes to the Flutter preferences file.
5. **Bundled immutable assets** — JSON/XML/SQLite/audio/fonts read from the app bundle.
6. **Firestore + Cloud Functions** — authoritative remote storage for Journey, Challenge, Fajr companions, and account data; Firestore's SDK maintains its own local persistence/cache when `persistenceEnabled: true`.
7. **Remote HTTP** — Quran translations/tafsir (QuranEnc) and Quran recitation audio (mp3quran CDN).
8. **Memory only** — active sessions, theme mode, and mock AI conversations.

Key conclusions:

- **Journey (`جاهد نفسك`)** and **Challenge (`تحدي 30 يوم`)** store domain data in **Firestore only**; they do not use Drift or SharedPreferences for journeys/challenges/tasks.
- **Adhkar (`الأذكار`)** reads bundled content from the Drift `adhkar` table, stores completion/schedule state in SharedPreferences, records completed sessions into Drift `routine_events`, and mirrors notification state into Android-native preferences.
- **Tasbih (`المسبحة`)** stores style/history in SharedPreferences, keeps the active count in memory, and records completed/saved counts into Drift `routine_events`.
- **Routine learner (`مجاهد يتعلم روتيني`)** reads `routine_events` from Drift and its enable flag from SharedPreferences. There is a `purgeBefore` API but no production caller.
- The **production Quran reader** does **not** use the Drift Quran tables. It reads bundled Tanzil XML assets through `QuranCatalog.load()`, stores reader state in SharedPreferences, fetches translations/tafsir from QuranEnc, and streams audio from `cdn.mp3quran.net`. Drift's Quran tables/repository are currently exercised only by `QuranDemoWidget` and tests.
- The app loads both Adhkar and Quran JSON into Drift during startup even though the Quran Drift data is not read by the production reader.

---

## 1. Database overview

### 1.1 Drift database

| Property | Verified implementation |
| --- | --- |
| Engine | Drift `^2.34.4` over SQLite (`drift`, `drift_dev`, `sqlite3`, `sqlite3_flutter_libs`) |
| Database class | `AppDatabase` in `lib/core/database/app_database.dart` |
| Generated code | `lib/core/database/app_database.g.dart` (must not be hand-edited) |
| Schema version | `4` |
| Production instance | `AppDatabase.instance`, a static lazy singleton |
| Production file | `<applicationDocumentsDirectory>/mujahid.sqlite` |
| Path resolution | `path_provider` → `getApplicationDocumentsDirectory()`; path joined with `path` |
| Native executor | `NativeDatabase.createInBackground(file)` wrapped in `LazyDatabase` |
| Construction behavior | Constructing/ referencing `AppDatabase.instance` opens nothing; the file is opened on the first query |
| Test database | `AppDatabase.inMemory()` → `NativeDatabase.memory()` |
| Tables | `throwaway_entries`, `adhkar`, `local_metadata`, `quran_surahs`, `quran_ayahs`, `routine_events` |
| Custom pragmas / WAL | None in `AppDatabase`; no `beforeOpen`, custom `PRAGMA`, WAL setting, foreign-key enablement, or explicit `CREATE INDEX` |
| Declared foreign keys | None in the Drift schema |
| Declared secondary indexes | None; only primary-key autoindexes/rowid tables |
| Production `close()` | None found; the singleton remains open for the process lifetime |
| Test cleanup | Tests use `addTearDown(database.close)` |

On Android, Flutter's application documents directory is normally an app-private path such as `/data/user/0/com.example.mujahid/app_flutter`, so the database is normally `/data/user/0/com.example.mujahid/app_flutter/mujahid.sqlite`. The exact path is resolved at runtime through `path_provider`; no literal path is hard-coded.

### 1.2 Drift table inventory

| Table | Dart table class | Generated row class | Populated by | Read/written in production |
| --- | --- | --- | --- | --- |
| `throwaway_entries` | `ThrowawayEntries` (inline in `app_database.dart`) | `ThrowawayEntry` | Tests only | Not used by features |
| `adhkar` | `Adhkar` (`tables/adhkar_table.dart`) | `AdhkarData` | `AdhkarLoader` during startup | Read by `DriftAdhkarRepository`; written only by loader |
| `local_metadata` | `LocalMetadata` (`tables/local_metadata_table.dart`) | `LocalMetadataData` | `AdhkarLoader`, `QuranLoader` | Version key/value store for content importers |
| `quran_surahs` | `QuranSurahs` (`tables/quran_surahs_table.dart`) | `QuranSurah` | `QuranLoader` during startup | Read only by `DriftQuranRepository` (demo/tests) |
| `quran_ayahs` | `QuranAyahs` (`tables/quran_ayahs_table.dart`) | `QuranAyah` | `QuranLoader` during startup | Read only by `DriftQuranRepository` (demo/tests) |
| `routine_events` | `RoutineEvents` (`tables/routine_events_table.dart`) | `RoutineEvent` | `DriftRoutineEventRepository.record` via `RecordRoutineCompletion` | Read by `GetRoutinePatterns`/routine UI; written by Adhkar, Tasbih, Quran wird |

### 1.3 Seeded local data volume

| Dataset | Asset | Verified content |
| --- | --- | --- |
| Adhkar | `assets/data/adhkar.json` (~182 KB) | 299 entries, 299 unique IDs, 14 categories, 270 entries with `virtue: null` |
| Quran JSON (Drift import) | `assets/data/quran_uthmani.json` (~1.55 MB) | 114 surahs, 6,236 ayahs |
| Quran XML (production reader) | `assets/quran/quran-uthmani.xml` (~1.54 MB), `assets/quran/quran-data.xml` (~77 KB) | 114 surahs, 6,236 verses, 604 pages, 30 juz, 60 hizb, 240 quarter-hizb anchors |
| Hadith SQLite | `assets/data/hadith.sqlite` (684,032 bytes) | 450 hadiths, 2 books (`bukhari`, `muslim`, 225 each), FTS5 table + shadow tables |
| Hadith metadata | Inside `hadith.sqlite` table `hadith_meta` | `schema_version=1`, source repo `fawazahmed0/hadith-api`, editions `ara-bukhari, ara-muslim (v1)`, Sahih-only curation, `record_count=450` |

The Adhkar asset has 299 rows despite `LICENSE_ADHKAR.md` and two tests still saying 302. Historical notes: commit `6af5883` used 49 entries/7 sections; commit `afc4158` introduced the current/expanded dataset; `assets/data/adhkar.bak.json` reportedly has 318 entries.

### 1.4 Separate hadith SQLite database

`AssetHadithRepository` does not use Drift. On first access it copies `assets/data/hadith.sqlite` from the Flutter asset bundle to `<app documents>/hadith_v4.sqlite` if that destination does not exist. Every query then:

1. opens a fresh read-only connection with `sqlite3.open(path, mode: OpenMode.readOnly)`,
2. executes `PRAGMA query_only = ON`,
3. runs the query synchronously through `sqlite3`,
4. closes the connection in a `finally` block.

The destination filename is versioned (`hadith_v4.sqlite`); existing copies are reused and not overwritten. There is no update check other than changing the filename constant. The bundled schema has a declared `REFERENCES hadith_book(id)` on `hadith.book_id`, but the runtime does not enable `PRAGMA foreign_keys = ON`; the database is read-only and all reads use joins, so the constraint is not actively enforced at runtime.

---

## 2. Complete schema

Column names below are the actual **SQLite column names** in the Drift tables, with the Dart property name where it differs. Drift generates the DDL at runtime; the authoritative column definitions are in `lib/core/database/app_database.g.dart` and the table classes under `lib/core/database/tables/`.

SQLite type notes verified from generated Drift code:

- `DriftSqlType.int` → SQLite `INTEGER`.
- `DriftSqlType.string` → SQLite `TEXT`.
- `DriftSqlType.bool` → SQLite `INTEGER`/`BOOLEAN` with `CHECK ("column" IN (0, 1))`; generated code exposes `sajda` with this check.
- `DriftSqlType.dateTime` in `routine_events.occurredAt` uses Drift's default SQLite mapping: **Unix epoch seconds as an integer** (`storeDateTimesAsText` is not overridden in this app). Sub-second precision is therefore not stored in `occurredAt`.
- No table declares extra `UNIQUE` constraints, foreign keys, `CHECK` constraints other than `sajda`, or indexes beyond primary keys.

### 2.1 `throwaway_entries`

Defined inline as `class ThrowawayEntries extends Table` in `lib/core/database/app_database.dart`. It exists solely as a pipeline smoke-test table.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `id` | `id` | `INTEGER` | No | `PRIMARY KEY AUTOINCREMENT` | SQLite rowid alias |
| `value` | `value` | `TEXT` | No | — | Test payload |

Used only by `test/core/database/app_database_test.dart`, which inserts and reads one row through native in-memory SQLite. It is still created by `onCreate` on fresh production installs because it is in the `@DriftDatabase(tables: [...])` list.

### 2.2 `adhkar`

Defined in `lib/core/database/tables/adhkar_table.dart`. Read-only content table imported from `assets/data/adhkar.json`.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `id` | `id` | `TEXT` | No | `PRIMARY KEY` | Source ID such as `m-1`, `s-1`, `ap-1`; stable identity used by completions |
| `category` | `category` | `TEXT` | No | — | Arabic category name, e.g. `أذكار الصباح` |
| `text` | `content` | `TEXT` | No | — | Dhikr body; mapped to Dart `content` and to domain `Dhikr.text` |
| `repeatCount` | `repeatCount` | `INTEGER` | No | — | Target repetition count from JSON `repeatCount` |
| `source` | `source` | `TEXT` | No | — | Hadith/source reference |
| `virtue` | `virtue` | `TEXT` | Yes | — | Optional virtue text; absent/null for 270 of 299 entries |

No `title`, `categoryId`, `order`, or `note` column exists. The repository derives category slugs and display order in Dart, derives a short dhikr title from the first clause of `text`, and estimates minutes as `max(1, ceil(repeatCount / 10))`.

### 2.3 `local_metadata`

Defined in `lib/core/database/tables/local_metadata_table.dart`. A small key/value store for bundled-content import versions, deliberately separate from Drift's schema version.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `key` | `key` | `TEXT` | No | `PRIMARY KEY` | Currently `adhkar_content_version`, `quran_content_version` |
| `value` | `value` | `TEXT` | No | — | Decimal integer stored as text, parsed with `int.tryParse` |

Current values after successful import:

| Key | Written by | Current constant |
| --- | --- | --- |
| `adhkar_content_version` | `AdhkarLoader` | `kAdhkarContentVersion = 6` |
| `quran_content_version` | `QuranLoader` | `kQuranContentVersion = 1` |

### 2.4 `quran_surahs`

Defined in `lib/core/database/tables/quran_surahs_table.dart`.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `number` | `number` | `INTEGER` | No | `PRIMARY KEY` | 1-based surah number (`1..114`) |
| `name` | `name` | `TEXT` | No | — | Surah name from JSON |
| `type` | `type` | `TEXT` | No | — | Revelation type from JSON (`meccan` / `medinan` per README) |

The `notice` field present in the JSON parser is not stored in this table.

### 2.5 `quran_ayahs`

Defined in `lib/core/database/tables/quran_ayahs_table.dart`.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `surah_id` | `surahId` | `INTEGER` | No | Composite PK part 1 | Logically references `quran_surahs.number`, but **no FK is declared** |
| `number` | `number` | `INTEGER` | No | Composite PK part 2 | Ayah number within the surah |
| `text` | `content` | `TEXT` | No | — | Verbatim ayah text; mapped to domain `QuranAyah.text` |
| `page` | `page` | `INTEGER` | Yes | — | Always `NULL` from current `QuranLoader`; JSON asset does not provide mapping |
| `juz` | `juz` | `INTEGER` | Yes | — | Always `NULL` from current loader |
| `rub_id` | `rubId` | `INTEGER` | Yes | — | Always `NULL` from current loader |
| `sajda` | `sajda` | `BOOLEAN` (INTEGER 0/1) | No | `DEFAULT false`, `CHECK ("sajda" IN (0, 1))` | Loader explicitly inserts `false` |

The composite primary key is `(surah_id, number)`. There is no explicit `rowid`/auto-increment surrogate key. `DriftQuranRepository.getAyahs` filters by `surah_id` and orders by `number` ascending. `getSurahs` has no `ORDER BY`; current insertion order produces `1..114`, but the interface explicitly warns callers not to rely on ordering.

The current bundled JSON has no navigation metadata, so all Drift navigation columns are `NULL` and `sajda=false`. The production XML catalog, by contrast, validates and exposes page/juz/hizb/quarter anchors in memory from `quran-data.xml`.

### 2.6 `routine_events`

Defined in `lib/core/database/tables/routine_events_table.dart`. Local-only metadata about completed worship sessions; it stores no worship text or content.

| SQLite column | Dart property | SQLite type | Null | Key / default | Notes |
| --- | --- | --- | --- | --- | --- |
| `id` | `id` | `TEXT` | No | `PRIMARY KEY` | Deterministic session ID; `insertOnConflictUpdate` overwrites by this key |
| `activityType` | `activityType` | `TEXT` | No | — | Enum `.value`: `adhkar`, `tasbih`, or `quran`; no CHECK constraint |
| `activityKey` | `activityKey` | `TEXT` | No | — | Semantic key: category slug/ID, `tasbih`, or `khatma:<days>` |
| `occurredAt` | `occurredAt` | `INTEGER` | No | — | Drift `dateTime`; stored as Unix seconds in default SQLite mapping |
| `durationSeconds` | `durationSeconds` | `INTEGER` | Yes | — | Currently supplied by Adhkar session completion; optional elsewhere |
| `count` | `count` | `INTEGER` | Yes | — | Supplied by Tasbih completion/save and Quran wird completion |

There are no declared foreign keys, indexes, or retention columns. `DriftRoutineEventRepository.load` orders all selected rows by `occurredAt DESC`, optionally filters by `activityType` and `occurredAt >= since`, then maps known enum values; rows with an unknown `activityType` string are silently dropped after retrieval. `purgeBefore(DateTime cutoff)` deletes rows with `occurredAt < cutoff`, but no production caller was found.

### 2.7 Actual write IDs and keys in `routine_events`

| Source | `id` format | `activityType` | `activityKey` | `occurredAt` | `durationSeconds` | `count` |
| --- | --- | --- | --- | --- | --- | --- |
| Adhkar completed session | `adhkar:<categoryId>:<startedAtMicroseconds>` | `adhkar` | `categoryId` (slug passed by session store) | `DateTime.now()` at completion callback | `session.elapsed.inSeconds` | `NULL` |
| Tasbih session | `tasbih:<startedAtMicroseconds>` | `tasbih` | `tasbih` | `DateTime.now()` when completion/save records it | `NULL` | current controller count |
| Quran daily wird marked complete | `quran-wird-<yyyy-MM-dd>` | `quran` | `khatma:<khatmaDays>` (e.g. `khatma:30`) | `now` passed to `QuranWirdStore.toggle` | `NULL` | `ceil(totalUnits / khatmaDays)`, where `totalUnits` is `604` if structured page metadata exists, otherwise `6236` |

`QuranWirdStore.toggle` records an event only when transitioning from not-completed to completed. Unchecking a day removes it from the SharedPreferences list but does **not** delete the corresponding `routine_events` row.

### 2.8 Separate `hadith_v4.sqlite` schema

Verified by opening the bundled asset read-only with Python `sqlite3`. This schema is independent of Drift and is not migrated by `AppDatabase`.

| Object | SQL / structure | Notes |
| --- | --- | --- |
| `hadith_book` | `id TEXT PRIMARY KEY`, `name TEXT NOT NULL` | 2 rows: `bukhari` → `صحيح البخاري`, `muslim` → `صحيح مسلم` |
| `hadith` | `id TEXT PRIMARY KEY`, `book_id TEXT NOT NULL REFERENCES hadith_book(id)`, `number INTEGER NOT NULL`, `text TEXT NOT NULL`, `grades TEXT` | 450 rows; `id` format `bookId:number`; `grades` is JSON text such as `[{"name":"البخاري","grade":"صحيح"}]` |
| `hadith_fts` | `CREATE VIRTUAL TABLE hadith_fts USING fts5(id, text, content='hadith', content_rowid='rowid')` | FTS5 external-content index over `hadith` |
| `hadith_fts_*` | `hadith_fts_config`, `hadith_fts_data`, `hadith_fts_docsize`, `hadith_fts_idx` | FTS5 shadow tables |
| `hadith_meta` | key/value metadata with primary key; 5 rows | `schema_version`, `source_repo`, `source_editions`, `curation`, `record_count` |
| `idx_hadith_book_number` | `CREATE INDEX idx_hadith_book_number ON hadith(book_id, number)` | Supports canonical ordering/paging |
| `idx_hadith_number` | `CREATE INDEX idx_hadith_number ON hadith(number)` | Number lookup/sort helper |
| Autoindexes | `sqlite_autoindex_hadith_1`, `sqlite_autoindex_hadith_book_1`, `sqlite_autoindex_hadith_meta_1` | From primary keys |

Search behavior in `AssetHadithRepository.search`:

1. Empty/whitespace query falls back to `getHadiths`.
2. Normalizes Arabic (removes diacritics/tatweel, unifies alef/yeh/taa marbuta, lowercases) and searches in Dart by loading **all** hadiths (450 today), including book name in the searchable text.
3. If no all-terms match, retries stripping a leading `ال` from terms.
4. If still no match, tries an FTS5 `MATCH` query with quoted terms; if SQLite throws `SqliteException`, falls back to `WHERE h.text LIKE ?` using the raw trimmed query.

---

## 3. Entity relationships and ER diagram

### 3.1 Relationships actually enforced vs logical

| Relationship | Declared in schema? | Enforced by code? | Notes |
| --- | --- | --- | --- |
| `quran_ayahs.surah_id` → `quran_surahs.number` | No | Partially, by `QuranLoader` inserting ayahs under their parsed surah and deleting both tables together | Direct writes could create orphans; no `REFERENCES`/foreign-key pragma |
| `local_metadata` ↔ `adhkar` / Quran content | No | By loader convention only | Metadata keys indicate which content version is loaded; no link table |
| `routine_events` → Adhkar category / Tasbih / Quran | No | Conventionally through `activityType` + `activityKey` | No foreign key; `activityType` is free-form text; unknown values ignored on read |
| SharedPreferences `adhkar_completed_at_v1` dhikr IDs → `adhkar.id` | No | Conventionally | SharedPreferences can retain stale IDs if content changes; no DB check |
| `hadith.book_id` → `hadith_book.id` | Yes, in asset SQLite | Data is read-only and joined; runtime does not set `PRAGMA foreign_keys=ON` | No Drift involvement |
| `hadith_fts` → `hadith` | FTS5 external content configuration | Managed by SQLite FTS5; query joins `hadith_fts f JOIN hadith h ON h.id = f.id` | Shadow tables are internal |

### 3.2 Drift ER diagram

```mermaid
erDiagram
    ADHKAR {
        TEXT id PK
        TEXT category
        TEXT text
        INTEGER repeatCount
        TEXT source
        TEXT virtue "nullable"
    }

    LOCAL_METADATA {
        TEXT key PK
        TEXT value
    }

    QURAN_SURAHS {
        INTEGER number PK
        TEXT name
        TEXT type
    }

    QURAN_AYAHS {
        INTEGER surah_id PK
        INTEGER number PK
        TEXT text
        INTEGER page "nullable"
        INTEGER juz "nullable"
        INTEGER rub_id "nullable"
        BOOLEAN sajda "default false, CHECK 0/1"
    }

    ROUTINE_EVENTS {
        TEXT id PK
        TEXT activityType
        TEXT activityKey
        INTEGER occurredAt "DateTime as Unix seconds"
        INTEGER durationSeconds "nullable"
        INTEGER count "nullable"
    }

    THROWAWAY_ENTRIES {
        INTEGER id PK "AUTOINCREMENT"
        TEXT value
    }

    QURAN_SURAHS ||--o{ QURAN_AYAHS : "logical only, no FK"
    ADHKAR ||--o{ ROUTINE_EVENTS : "logical convention only: activityType=adhkar, activityKey=category slug"
```

`LOCAL_METADATA` and `THROWAWAY_ENTRIES` are standalone. The connections involving `ADHKAR` and `ROUTINE_EVENTS` are semantic conventions, not database constraints.

### 3.3 Separate hadith ER diagram

```mermaid
erDiagram
    HADITH_BOOK {
        TEXT id PK
        TEXT name
    }

    HADITH {
        TEXT id PK
        TEXT book_id FK
        INTEGER number
        TEXT text
        TEXT grades "JSON text, nullable"
    }

    HADITH_FTS {
        TEXT id
        TEXT text
    }

    HADITH_BOOK ||--o{ HADITH : "book_id references id"
    HADITH ||--|| HADITH_FTS : "external-content FTS5 over rowid"
```

### 3.4 Cross-store relationship map

```mermaid
flowchart LR
    subgraph Bundle["Bundled immutable assets"]
        AZ["assets/data/adhkar.json"]
        QJ["assets/data/quran_uthmani.json"]
        QX["assets/quran/*.xml"]
        HS["assets/data/hadith.sqlite"]
    end

    subgraph Drift["mujahid.sqlite (Drift)"]
        T_ADHKAR["adhkar"]
        T_META["local_metadata"]
        T_QS["quran_surahs"]
        T_QA["quran_ayahs"]
        T_RE["routine_events"]
    end

    subgraph Prefs["Flutter SharedPreferences"]
        P_AC["adhkar_completed_at_v1"]
        P_AS["adhkar_schedule_v1"]
        P_QR["quran.reader.*"]
        P_TB["good_deeds*"]
        P_RT["intelligent_reminders_enabled_v1"]
        P_PR["prayer_* / qibla_*"]
        P_FJ["fajr_*"]
    end

    subgraph Native["Android native SharedPreferences"]
        N_AS["adhkar_native_schedule"]
        N_PA["prayer_alarm_schedule"]
        N_FA["fajr_local_call_alarms"]
        N_MD["MusicDetectionPrefs / MusicNotificationActions"]
        N_FL["flutter.quran.reader.audioReciter"]
        N_FH["flutter.fajr_local_history"]
    end

    subgraph Cloud["Firebase / HTTP"]
        FS["Firestore: users/{uid}/journeys, challenges, fajr*"]
        FN["Cloud Functions europe-west1 (Fajr)"]
        QE["QuranEnc API"]
        AUD["cdn.mp3quran.net"]
    end

    AZ --> T_ADHKAR
    QJ --> T_QS
    QJ --> T_QA
    AZ --> T_META
    QJ --> T_META
    HS -->|copy once| HCOPY["documents/hadith_v4.sqlite"]
    QX --> QPAGE["QuranPage in-memory catalog"]
    T_ADHKAR --> UI_ADHKAR["Adhkar pages"]
    T_RE --> ROUTINE["GetRoutinePatterns / routine UI"]
    P_AC --> UI_ADHKAR
    P_AS --> N_AS
    UI_ADHKAR -->|session completion| T_RE
    P_TB --> T_RE
    QPAGE --> T_RE
    P_RT --> ROUTINE
    P_QR --> QPAGE
    QPAGE --> QE
    QPAGE --> AUD
    QPAGE --> N_FL
    N_FL --> N_FH
    FS --> JOURNEY["Journey / Challenge UI"]
    FS --> FAJR["Fajr companions UI"]
    FN --> FS
    P_FJ --> FAJR
    P_PR --> N_PA
```

---

## 4. Access layer

### 4.1 Database binding, bootstrap, and loaders

- **`AppDatabase`** (`lib/core/database/app_database.dart`)
  - Lazy singleton via `static final AppDatabase instance = AppDatabase.lazy()`.
  - `AppDatabase.lazy()` resolves the documents directory and `mujahid.sqlite` only when `LazyDatabase` runs on first query, then opens with `NativeDatabase.createInBackground`.
  - `AppDatabase.inMemory()` is for tests.
  - `schemaVersion => 4`; migration strategy described in section 6.
- **`lib/main.dart`**
  - `WidgetsFlutterBinding.ensureInitialized()`.
  - Starts `_initializeApp()` and stores the future in `AppBootstrap.ready`, calls `.ignore()`, waits one second, then `runApp(const MujahidApp())`.
  - `_initializeApp()` initializes SharedPreferences, loads/applies Adhkar schedule, initializes Firebase with Firestore `persistenceEnabled: true`, runs `AdhkarLoader(database: AppDatabase.instance).loadIfNeeded()`, runs `QuranLoader(database: AppDatabase.instance).loadIfNeeded()`, loads `AdhkarCompletionStore` and `RoutineSettingsStore`, optionally refreshes routine reminders, and connects debug emulators if enabled.
  - Both loader calls are individually wrapped in `try/catch`; failures are logged with `debugPrint` and startup continues.
- **`AppBootstrap`** (`lib/app/app_bootstrap.dart`)
  - Holds `static Future<void> ready`.
  - `connectToEmulatorsIfEnabled()` only in debug mode with `USE_FIRESTORE_EMULATOR=true`; connects Firestore port 8080 and Auth port 9099 (default emulator host `10.0.2.2`).
  - Firestore repositories await `AppBootstrap.ready` before their first Firestore resolution.
  - `SplashPage` awaits `AppBootstrap.ready` before navigating; `GoRouterRefreshStream` also awaits it before touching FirebaseAuth.
- **`AdhkarLoader`** (`lib/core/database/adhkar_loader.dart`)
  - Asset: `assets/data/adhkar.json`; metadata key `adhkar_content_version`; current version `6`.
  - `loadIfNeeded({contentVersion = 6})` reads stored version from `local_metadata`. Equal → returns `false` without querying JSON.
  - Otherwise parses JSON, validates each item is a map and fields have expected types (`id`, `category`, `text`, `repeatCount`, `source`, optional `virtue`), then in one transaction deletes all `adhkar` rows, batch-inserts parsed rows, upserts metadata version, returns `true`.
  - Has no explicit expected row count check (unlike Quran); tests assert 299 loaded rows and 14 categories with unique IDs.
- **`QuranLoader`** (`lib/core/database/quran_loader.dart`)
  - Asset: `assets/data/quran_uthmani.json`; metadata key `quran_content_version`; current version `1`.
  - `loadIfNeeded({contentVersion = 1})` checks stored version; equal → returns `false`.
  - Parses JSON and enforces exactly 114 surahs, each with non-empty verses, non-empty verse text, integer verse IDs, and total 6,236 ayahs.
  - In one transaction deletes `quran_ayahs`, deletes `quran_surahs`, batch-inserts surahs then ayahs, inserts nav fields as `NULL`/sajda `false`, and upserts metadata version.
  - Does not delete/alter `adhkar`, `routine_events`, or other tables.

### 4.2 Adhkar access

- **Domain interface**: `AdhkarRepository` (`lib/features/adhkar/domain/repositories/adhkar_repository.dart`) exposes `getCategories()` and `getCategory(String id)`.
- **Drift implementation**: `DriftAdhkarRepository` (`lib/features/adhkar/data/repositories/drift_adhkar_repository.dart`)
  - Takes an `AppDatabase`; read-only, stateless, no cache/streams.
  - `getCategories()` selects all rows, groups by `category`, sorts categories against a hard-coded 14-name display-order list (unknown names appended), and sorts dhikrs inside each category by the trailing number in `id` (`_idNumber`).
  - Maps Arabic category names to stable slugs: `morning`, `evening`, `sleep`, `wake`, `cleanliness`, `prayer`, `after_prayer`, `food`, `travel`, `hardship`, `death`, `weather`, `social`, `virtues`; unknown names use the raw name.
  - Builds UI metadata (`subtitle`, `detail`, `sessionTitle`, `wirdLabel`, `completionNote`), derives `Dhikr.title` from first clause of `content` (max 48 chars with ellipsis), estimates minutes as `max(1, ceil(repeatCount / 10))`.
  - If table is empty (loader failed), returns `[]`; unknown category returns `null`.
- **Provider**: `AdhkarRepositoryProvider` (`lib/features/adhkar/data/repositories/adhkar_repository_provider.dart`) exposes `instance` (`_override ?? DriftAdhkarRepository(database: AppDatabase.instance)`) and test-only `override` setter.
- **State stores** (`lib/features/adhkar/presentation/state/`):
  - `AdhkarCompletionStore` — singleton; loads `adhkar_completed_at_v1` from SharedPreferences, drops entries ≥24 hours old, rewrites prefs; supports `markCompleted`, `isCompleted`, `purgeExpired`, `clear`. Persisted JSON is a map `{dhikrId: epochMillis}`; the loader also accepts integer epoch milliseconds or parseable date strings per value. Corrupt JSON is caught as `FormatException` and ignored (state starts empty).
  - `AdhkarScheduleStore` — singleton; loads/persists `adhkar_schedule_v1` JSON object with fields `morningEnabled`, `eveningEnabled`, `morningTime`, `eveningTime`, `generalEnabled`, `startTime`, `endTime`, `intervalMinutes`. Defaults: morning `06:30`, evening `16:30`, general window `06:00`–`22:00`, interval `30`. Writes are rollback-on-failure around `_persist()` and `onScheduleChanged` notification.
  - `AdhkarSessionStore` / `AdhkarSessionController` — active category sessions in memory only; expiry listener resets completed dhikrs when the 24-hour store expires; on session completion calls unawaited `RecordRoutineCompletion().adhkarSession(...)`.
- **Notification bridge**: `AdhkarNotificationScheduler` (`lib/core/notifications/adhkar_notification_scheduler.dart`) calls Android `MethodChannel('com.example.mujahid/adhkar_reminders')` with `configure`/`restore`; native side persists a mirror in `adhkar_native_schedule`. On app resume (`MujahidApp` lifecycle observer), expired completions are purged and `AdhkarNotificationScheduler.apply` is called again.

### 4.3 Quran access

- **Production path (`QuranPage`)** (`lib/features/quran/presentation/pages/quran_page.dart`)
  - Loads `QuranCatalog.load()` from `assets/quran/quran-uthmani.xml` + `assets/quran/quran-data.xml` through `TanzilQuranRepository`/`QuranCatalog` (`lib/features/quran/data/repositories/tanzil_quran_repository.dart`).
  - Static in-memory cache `QuranCatalog._defaultCatalog`; loads both XML strings, parses and validates 114 surahs, verse sequences, metadata ayah counts, 604 pages, 30 juz, 240 quarters; falls back to text-only parsing only if metadata asset is missing (not inferred navigation).
  - Stores reader state/settings in SharedPreferences (`quran.reader.*`).
  - Uses `QuranEncContentRepository` (`lib/features/quran/data/repositories/quranenc_content_repository.dart`) for `GET https://quranenc.com/api/v1/...` translations/tafsir with no local content cache; edition keys are saved in prefs.
  - Audio uses `AudioPlayer` with URLs from `QuranReciter.verified` (`lib/features/quran/data/services/quran_recitation_catalog.dart`): six reciters on `https://cdn.mp3quran.net/audio/<path>/<NNN>.mp3`.
  - `QuranWirdStore` (`lib/features/quran/presentation/state/quran_wird_store.dart`) persists completed days to `quran.reader.completedWirdDays` and records `routine_events` via `RecordRoutineCompletion.quranSession`.
  - `QuranProgressStore` (`lib/features/quran/presentation/state/quran_progress_store.dart`) saves last surah/page in prefs.
- **Drift path (not used by production Quran reader)**
  - `QuranRepository` interface (`lib/features/quran/domain/repositories/quran_repository.dart`) with `getSurahs()`, `getSurah(int)`, `getAyahs(int, {limit})`.
  - `DriftQuranRepository` (`lib/features/quran/data/repositories/drift_quran_repository.dart`) reads `quran_surahs`/`quran_ayahs`; no ordering on `getSurahs`, explicit ascending `number` order on `getAyahs`; navigation fields mapped as stored (`NULL` currently).
  - `QuranDemoWidget` (`lib/features/quran/presentation/widgets/quran_demo_widget.dart`) explicitly documents itself as a minimal technical demonstration that “The real reading interface will replace this later”; it reads Al-Fatihah through a supplied `QuranRepository`.
  - No production screen constructs `DriftQuranRepository`; references are limited to `quran_demo_widget.dart` and tests.

### 4.4 Routine learner access

- **Domain types** under `lib/features/intelligent_reminders/domain/`:
  - `RoutineActivityType { adhkar, tasbih, quran }` with `value => name` and `fromValue`.
  - `RoutineCompletionEvent { id, activityType, activityKey, occurredAt, durationSeconds?, count? }`.
  - `RoutinePattern { activityType, activityKey, anchorMinutes, sampleCount, distinctDays, confidence, isEligible }`.
- **Repository interface**: `RoutineEventRepository` (`domain/repositories/routine_event_repository.dart`) declares `record`, `load({activityType, since})`, `purgeBefore`.
- **Drift implementation**: `DriftRoutineEventRepository` (`lib/features/intelligent_reminders/data/repositories/drift_routine_event_repository.dart`)
  - `defaultInstance()` uses `AppDatabase.instance`.
  - `record` uses `into(routineEvents).insertOnConflictUpdate(...)`, so repeating the same event ID overwrites that row.
  - `load` orders by `occurredAt DESC`, applies optional type/since filters, and skips unknown `activityType` strings.
  - `purgeBefore` deletes old rows by `occurredAt < cutoff`.
- **Use cases**
  - `RecordRoutineCompletion` (`domain/use_cases/record_routine_completion.dart`) wraps `record` with session helpers:
    - `adhkarSession(sessionId, categoryId, occurredAt, durationSeconds)` → `activityType=adhkar`, `activityKey=categoryId`.
    - `tasbihSession(sessionId, occurredAt, count)` → `activityType=tasbih`, `activityKey='tasbih'`.
    - `quranSession(sessionId, activityKey, occurredAt, count?, durationSeconds?)` → `activityType=quran`.
  - `GetRoutinePatterns` (`domain/use_cases/get_routine_patterns.dart`) loads all events from repository and runs `LearnRoutinePatterns`.
  - `LearnRoutinePatterns` (`domain/use_cases/learn_routine_patterns.dart`) is deterministic/local. Per activity type, groups events by `activityKey`, selects the key with the most events (first on tie), buckets local hour/minute into 30-minute windows, picks the strongest bucket, calculates confidence = strongest bucket count / total for selected key, and marks eligible when `sampleCount >= 5` and `distinctDays >= 3` (30-minute bucket, thresholds constructor-configurable).
  - `RefreshRoutineReminders` (`domain/use_cases/refresh_routine_reminders.dart`) loads patterns, reads prayer quiet windows, and reschedules local notifications through `RoutineNotificationScheduler`; when disabled or notifications not allowed, cancels routine IDs only.
  - `RoutineSettingsStore` (`data/local/routine_settings_store.dart`) loads/persists `intelligent_reminders_enabled_v1` bool (default `false`) and notifies listeners.
  - `RoutineEnableController` (`presentation/state/routine_enable_controller.dart`) handles enable/permission flow; `IntelligentRemindersInfoPage` displays `GetRoutinePatterns()` results and toggles settings.
- **Writers**
  - Adhkar: `AdhkarSessionStore` completion callback (fire-and-forget Future).
  - Tasbih: `GoodDeedsPage._recordRoutineEvent` when finite target is reached and/or on save-to-history (fire-and-forget; guarded once per session).
  - Quran wird: `QuranWirdStore.toggle` (awaited when marking complete).

### 4.5 Hadith access

- **Domain interface**: `HadithRepository` (`lib/features/hadith/domain/repositories/hadith_repository.dart`) with `getHadiths`, `getHadith`, `getDailyHadith`, `getBooks`, `getCount`, `search`.
- **Production provider**: `HadithRepositoryProvider` (`lib/features/hadith/data/repositories/hadith_repository_provider.dart`) loads `assets/data/hadith.sqlite` with `rootBundle.load` once (cached Future `_production`) and builds `AssetHadithRepository`; supports test override that clears `_production`.
- **Repository**: `AssetHadithRepository` (`lib/features/hadith/data/repositories/asset_hadith_repository.dart`) as described in §1.4 and §2.8. `getHadiths` orders by `book_id, number` with `LIMIT/OFFSET`; `getDailyHadith` computes a deterministic index for the date via `dailyIndexOf` (`lib/features/hadith/domain/hadith_daily.dart`) and fetches one row; `getBooks` reads `hadith_book`; `getCount` counts `hadith`.
- **Callers**: `HadithCollectionPage`, `HadithDetailPage`, and home page daily hadith call `HadithRepositoryProvider.instance`.

### 4.6 Other persistence access points

- **Prayer / qibla** (direct SharedPreferences):
  - `PrayerReminderSettings` (`lib/features/prayer/data/prayer_reminder_settings.dart`) loads/saves per-prayer enabled flags, adhan volume, default voice, per-prayer voices, legacy master flag, and migration flag. It performs a one-time legacy voice migration (`prayer_adhan_voice_migrated_v1`) mapping old `abdulbasit`/`attached` defaults to `naqshabandi`.
  - `PrayerTracker` (`lib/features/prayer/data/prayer_tracker.dart`) reads/writes daily per-prayer booleans keyed by date.
  - `CachedQiblaLocation` (`lib/features/prayer/data/cached_qibla_location.dart`) caches lat/long/timestamp; validates ranges; `isRecent` treats older than 24 hours as stale.
  - `PrayerNotificationService` (`lib/features/prayer/data/prayer_notification_service.dart`) schedules local notifications and on Android calls `MethodChannel('com.example.mujahid/prayer_alarms')`; `PrayerAlarmScheduler.kt` mirrors to native prefs and AlarmManager.
- **Fajr companions**:
  - `FajrCompanionsRepositoryImpl` (`lib/features/fajr_companions/data/repositories/fajr_companions_repository_impl.dart`) uses Firestore for friends/groups/schedules/sessions and Cloud Functions (`europe-west1`) for mutations and profile creation. Caches `fajr_username_<uid>`, `fajr_display_name_<uid>`, `fajr_photo_url_<uid>` in SharedPreferences; on callable failure falls back to cached values.
  - `FajrLocalStore` (`lib/features/fajr_companions/data/local/fajr_local_store.dart`) stores local contact-call lists and history JSON in SharedPreferences (`fajr_local_lists`, `fajr_local_history`, history capped at 500). `FajrLocalPlatform` calls `MethodChannel('com.example.mujahid/fajr_local')` for contact picking, permissions, and scheduling calls; native `FajrCallAlarm.kt` stores pending alarms in `fajr_local_call_alarms` and appends history directly to `FlutterSharedPreferences` key `flutter.fajr_local_history`.
- **Tasbih** (direct SharedPreferences + in-memory controller):
  - `GoodDeedsPage` (`lib/features/good_deeds/presentation/pages/good_deeds_page.dart`) reads/writes style `good_deeds.preferred_tasbih_style` (`beads` or `digital`; default `beads`).
  - `TasbihHistoryStore` (`lib/features/good_deeds/presentation/state/tasbih_history_store.dart`) stores JSON list under `good_deeds_tasbih_history_v1`, sorts newest first, validates entries, caps at `maxEntries = 200`, supports `clear` (removes key); malformed JSON returns empty list.
  - `CustomTasbihController` (`lib/features/good_deeds/presentation/state/custom_tasbih_controller.dart`) keeps dhikr/target/count/sessionId/startedAt in memory only; leaving screen discards it.
- **Journey / Challenge**: `FirestoreJourneyRepository` and `FirestoreChallengeRepository` (see mappings in §5) access Firestore only after awaiting `AppBootstrap.ready`; no Drift/prefs usage. They use Firestore batches and deterministic document IDs/merge writes.
- **Onboarding / settings / theme / music challenge**:
  - `OnboardingPage` writes `onboarding_completed = true`.
  - `MusicChallengePage` writes `self_discipline_active` bool and uses `MusicDetectionPlatform` (`MethodChannel('com.example.mujahid/music_detection')`) backed by native prefs.
  - `AppThemeController` holds `ValueNotifier<ThemeMode>` in memory only; no persistence.
  - `HomePage` reads `self_discipline_active` for UI state.

---

## 5. Feature-to-database mapping

| Feature (Arabic) | Primary persisted store | Exact storage locations | Read path | Write path | Notes |
| --- | --- | --- | --- | --- | --- |
| Journey (`جاهد نفسك`) | Firestore only | `users/{uid}/journeys/{journeyId}` fields: `id`, `battleType`, `startedAt`, `endedAt`, `updatedAt`. Subcollection `journey_day_records/{yyyy-MM-dd}` fields: `journeyId`, `date`, `status` (`completed`/`missed`), `updatedAt`. Active query: `endedAt == null`, order `startedAt DESC`, limit 1. | `watchJourneys`, `watchActiveJourney`, `watchDayAnswers` via Firestore `.snapshots()`; mapper `journey_firestore_mapper.dart`. | `startJourney` writes one batch (end previous + create new); `endActiveJourney` partial update; `answerToday` `.set(..., SetOptions(merge: true))` with date key as doc ID. | No Drift, no SharedPreferences for journey data. Offline writes queued by Firestore SDK when persistence enabled. Local date key derived from device-local date. |
| Challenge (`تحدي 30 يوم`) | Firestore only (plus separate self-discipline prefs for music/monitoring subfeature) | `users/{uid}/challenges/{challengeId}` fields: `id`, `startedAt`, `status` (`active`/`completed`/`abandoned`), `updatedAt`. Subcollection `challenge_task_records/{dayIndex_padded}_{taskKey}` fields: `challengeId`, `dayIndex` (1–30), `taskKey` (`prayer`, `quran`, `azkar`, `good_deed`, `personal_jihad`), `done`, `source` (`manual`/`prayer_log`), `updatedAt`. Active query: `status == active`, order `startedAt DESC`, limit 1. | `watchActiveChallenge`, `watchTaskRecords` snapshots; mapper `challenge_firestore_mapper.dart`. | `startChallenge` batch (abandon previous + create new); `endActiveChallenge` update status; `setTask` merge write with deterministic doc ID, only current day editable. | No Drift or prefs for challenge/tasks. Music challenge monitoring uses SharedPreferences `self_discipline_active` and native Android `MusicDetectionPrefs`/`MusicNotificationActions`. |
| Adhkar (`الأذكار`) | Drift for content; SharedPreferences for completion/schedule; Drift `routine_events` for session completion; Android native prefs for alarm mirror | Drift `adhkar` (299 rows), `local_metadata` key `adhkar_content_version=6`, `routine_events` rows `activityType=adhkar`; prefs `adhkar_completed_at_v1` (JSON map, 24h retention), `adhkar_schedule_v1`; native `adhkar_native_schedule`, `floating_adhkar`. | `AdhkarRepositoryProvider.instance` → `DriftAdhkarRepository` selects `adhkar`; category pages/session pages call `getCategories`/`getCategory`. Completion store checks prefs in memory. | Startup `AdhkarLoader` replaces rows transactionally. Completions update prefs via `AdhkarCompletionStore`; schedule updates prefs then Android method channel; session completion inserts/updates `routine_events`; active counter/session in memory. | `virtue` nullable. 14 categories ordered in Dart. Session store marks completed on each dhikr and records event on whole session completion. |
| Tasbih (`المسبحة`) | SharedPreferences + Drift `routine_events`; active session memory only | Prefs `good_deeds.preferred_tasbih_style`; `good_deeds_tasbih_history_v1` (JSON list, max 200); Drift `routine_events` `activityType=tasbih`, `activityKey=tasbih`, ID `tasbih:<startedAtMicros>`. | Style read in `GoodDeedsPage`; history read via `TasbihHistoryStore.load`; no Drift content reads. | Style set on toggle; save prepends history and caps 200; clear removes history key; finite completion or save records routine event via `RecordRoutineCompletion.tasbihSession` (fire-and-forget). | Does not read `adhkar` table; user types any dhikr. Active count reset/lost when state disposed; unlimited target records only when saved to history. |
| Routine learner (`مجاهد يتعلم روتيني`) | Drift + SharedPreferences | Drift `routine_events` (all rows read by `GetRoutinePatterns`); prefs `intelligent_reminders_enabled_v1` (default false). | `IntelligentRemindersInfoPage` calls `GetRoutinePatterns()` → `DriftRoutineEventRepository.load()` → `LearnRoutinePatterns`; startup `main` and settings tile trigger `RefreshRoutineReminders`. | `RoutineSettingsStore.setEnabled` persists flag; `RecordRoutineCompletion` inserts events from Adhkar/Tasbih/Quran; notification scheduling through `RoutineNotificationScheduler` (platform notifications). | No remote upload of events. `purgeBefore` exists but no production caller. Minimum 5 events and 3 distinct days for eligibility. |
| Quran reader / wird (`المصحف`) | Bundled XML assets + SharedPreferences + remote HTTP + Drift `routine_events` for wird check-in | Assets `assets/quran/quran-uthmani.xml`, `assets/quran/quran-data.xml`; prefs all `quran.reader.*` keys including `quran.reader.completedWirdDays`; Drift `routine_events` `activityType=quran`, id `quran-wird-<yyyy-MM-dd>`, key `khatma:<days>`; remote endpoints `quranenc.com/api/v1`, `cdn.mp3quran.net`. | `QuranCatalog.load()` parses XML; `SharedPreferences.getInstance()` loads reader state; `QuranEncContentRepository` fetches translation/tafsir on demand; `AudioPlayer` streams recitation URLs. | Prefs updated on navigation/settings/bookmarks/notes/memorization/khatma/wird; marking today's wird complete calls `QuranWirdStore.toggle` (prefs list + routine event). | **Production reader does not query Drift `quran_surahs`/`quran_ayahs`.** Drift Quran tables are loaded at startup but consumed only by `QuranDemoWidget`/tests. QuranEnc responses not cached locally; network required for translations/tafsir. |
| Hadith (`الأحاديث`) | Separate read-only SQLite copy | Asset `assets/data/hadith.sqlite`; runtime copy `<app documents>/hadith_v4.sqlite`; tables `hadith`, `hadith_book`, `hadith_fts`, `hadith_meta`, indexes `idx_hadith_book_number`, `idx_hadith_number`. | `HadithRepositoryProvider.instance` loads asset then `AssetHadithRepository`; each query opens read-only connection, `PRAGMA query_only=ON`, executes, closes. | First use copies asset to `hadith_v4.sqlite` if missing; no writes to SQLite data thereafter. | 450 Sahih hadiths (Bukhari/Muslim); Dart normalized search then FTS5 fallback then LIKE fallback. |
| Prayer / Qibla | SharedPreferences + Android native alarm state | Prefs `prayer_reminders`, `prayer_reminders_enabled_0..4`, `prayer_adhan_volume_percent`, `prayer_adhan_voice`, `prayer_adhan_voice_for_0..4`, `prayer_adhan_voice_migrated_v1`, `prayer_governorate`, `qibla_cached_latitude`, `qibla_cached_longitude`, `qibla_cached_location_time`, `prayer_check_<Y>_<M>_<D>_<0..4>`; native `prayer_alarm_schedule` keys `times`, `enabled`, `volume`, `voices`, `days`. | `PrayerReminderSettings.load`, `PrayerTracker.loadDay/loadDailyCounts`, `CachedQiblaLocation.load`, `PrayerPage` reads `prayer_governorate`. | Settings save prefs, schedule local notifications, and on Android send times/enabled/volume/voices to native scheduler; tracker toggles per-day booleans. | Qibla cache considered stale after 24h via `isRecent`; no pruning of old `prayer_check_*` keys found. |
| Fajr companions (`صحبة الفجر`) | Firestore/Cloud Functions + SharedPreferences cache/local lists + Android native alarms/history | Firestore collections `users/{uid}`, `friendRequests`, `friendships`, `userBlocks/{ownerUid}/blocked/{targetUid}`, `fajrGroups/{groupId}/members/{memberUid}`, `groupInvitations`, `fajrInviteCodes`, `fajrSchedules`, `fajrTriggers`, `fajrLocalTriggers`, `fajrSessions/{sessionId}/responses/{uid}`, `usernames`, `users/{uid}/devices`. Prefs `fajr_username_<uid>`, `fajr_display_name_<uid>`, `fajr_photo_url_<uid>`, `fajr_local_lists`, `fajr_local_history`. Native `fajr_local_call_alarms` (`records`) and `FlutterSharedPreferences` key `flutter.fajr_local_history`. | Firestore snapshots and Cloud Functions via `FajrCompanionsRepositoryImpl`; local store reads prefs; `FajrLocalPlatform` interacts with native alarms. | Cloud callables (`ensureFajrProfile`, friend/group/schedule/session functions) with region `europe-west1`; profile cache written on success; local lists saved to prefs; native alarm records/history updated. | Profile lookup uses cached username first; on callable `FajrRemoteException`, falls back to cached/fallback profile. Local history capped at 500 (native append keeps newest 500). |
| Onboarding / self-discipline / theme / AI assistant | SharedPreferences + Android native prefs + memory | Prefs `onboarding_completed`; `self_discipline_active`; native `MusicDetectionPrefs` (`monitoring_enabled`, `setup_pending`, `selected_surah`, `last_message`), `MusicNotificationActions` (`pending_action`); AI mock conversations/reports in `MockAssistantDataSource` memory only; theme mode in `AppThemeController` memory only. | Onboarding/home read prefs; MusicChallengePage reads/writes via platform; Settings/theme observe `ValueNotifier`; AI screens call mock data source. | `OnboardingPage._finishOnboarding` and `MusicChallengePage._setMonitoring` write prefs; native service writes music prefs; AI mutable lists in memory. | Theme selection is lost on process restart; AI conversations are not persisted across process restart. |
| Floating Adhkar (dormant UI) | Android native prefs | Native `floating_adhkar` key `floatingDhikrItems`; reads schedule prefs `adhkar_native_schedule`; `FloatingDhikrService` foreground service. | `FloatingDhikrService` loads items from intent/saved native pref. | Service saves JSON array to `floating_adhkar`. | `FloatingAdhkarPanel` is not instantiated/referenced by current screens/routes/tests; flow is effectively dormant. |

---

## 6. Migrations

### 6.1 Schema migration strategy

`AppDatabase.migration` in `lib/core/database/app_database.dart`:

```dart
@override
int get schemaVersion => 4;

@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (m) => m.createAll(),
  onUpgrade: (m, from, to) async {
    if (from < 2) {
      await m.createTable(adhkar);
      await m.createTable(localMetadata);
    }
    if (from < 3) {
      await m.createTable(quranSurahs);
      await m.createTable(quranAyahs);
    }
    if (from < 4) {
      await m.createTable(routineEvents);
    }
  },
);
```

Verified behaviors:

- Fresh installs (`onCreate`) create all six tables, including the unused `throwaway_entries`.
- Upgrade path only creates missing tables; it has no column alterations, backfills, data transforms, or destructive fallback.
- No `onDelete`, `beforeOpen`, `afterOpen`, or custom migration callbacks exist.
- Schema version is independent of content versions in `local_metadata`; asset changes bump content constants (`kAdhkarContentVersion`, `kQuranContentVersion`) rather than schema version.

### 6.2 Migration history (from git history of `app_database.dart` and table files)

| Commit | Change | Evidence |
| --- | --- | --- |
| `3871d32` `feat(database): add Drift local database and Adhkar loader` | Introduced Drift/`mujahid.sqlite` at schema v2; added `adhkar` + `local_metadata` (with `from < 2` branch); `throwaway_entries` already existed as v1 smoke table | `git log -p --follow -- lib/core/database/app_database.dart`: `-schemaVersion => 1` → `+schemaVersion => 2`, adds tables |
| `57a1151` `feat(quran): add offline Quran layer and Firestore journey/challenge support` | Bumped to v3; added `quran_surahs` + `quran_ayahs` (`from < 3`) | Same history: `schemaVersion => 2` → `3`, creates Quran tables |
| `67251f9` `feat: Finshed routine` | Bumped to v4; added `routine_events` (`from < 4`) | Same history: `schemaVersion => 3` → `4`, creates `routineEvents` |
| `afc4158` `feat: final touches` / `6af5883` | Adhkar JSON asset replacement/expansion and content version changes | `git log --oneline -- assets/data/adhkar.json`; asset currently 299/14, loader version 6 |

No migration files or schema snapshots (`.drift`, `build.yaml`, schema export directory) exist in the repo. The only migration test is `test/core/database/app_database_migration_test.dart`.

### 6.3 Migration test coverage and current failures

- `flutter test test/core/database/app_database_test.dart` — passes (1 test).
- `flutter test test/core/database/adhkar_loader_test.dart` — passes (3 tests: 299 first run, same-version no-op, changed-version replacement).
- `flutter test test/core/database/app_database_migration_test.dart` — **fails**: test simulates v2 by creating a fresh v4 in-memory DB, dropping `quran_ayahs`/`quran_surahs`, calling `migration.onUpgrade(Migrator(database), 2, 3)`, then expects 302 `adhkar` rows; actual bundled loader inserts 299.
  - The test also leaves the v4 `routine_events` table present because it started from `createAll()`, and manually calls `onUpgrade` rather than opening through Drift's generated migration path. It does not directly test v3→v4 or a real v1/v2/v3 file upgrade.
- `flutter test test/features/adhkar/data/drift_adhkar_repository_test.dart` — **fails** (2 pass, 1 fail): first test expects total 302 (and stale morning count 41; actual morning 22), while fresh data has 299 and 14 categories; the mapping/unknown-category tests pass.
- `flutter test test/features/quran/data/drift_quran_repository_test.dart` — passes (6 tests).
- `flutter test test/features/hadith/data/repositories/asset_hadith_repository_test.dart` — passes (4 tests).

### 6.4 Migration-related documentation drift

- `lib/core/database/README.md` says `schemaVersion` is currently `1`, but code says `4`.
- The same README describes `AppDatabase` as the foundation for “Quran text, bookmarks, last-read position, and adhkar,” but bookmarks and last-read position live in SharedPreferences, not SQLite.
- The same README says “Do not create it at app start,” while `main.dart` invokes both loaders against `AppDatabase.instance` during `_initializeApp()` startup.
- `lib/features/quran/README.md` says `Schema (Drift v3)` and “No screen displays this yet”; the actual schema is v4 and the production reader is `QuranPage` using XML assets, while the Drift repository is used only by the demo widget/tests.
- `LICENSE_ADHKAR.md` says 302 entries and mentions `ap-5`; current JSON has 299 entries and no `ap-5` (already documented in `docs/features/azkar.md`).

---

## 7. Persistence lifecycle

### 7.1 App startup

1. `main()` calls `WidgetsFlutterBinding.ensureInitialized()`.
2. `AppBootstrap.ready = _initializeApp()` starts in the background; `.ignore()` is attached to suppress unhandled errors from that future.
3. `main()` waits 1 second, then calls `runApp(const MujahidApp())`. The splash page starts its 3-second intro animation immediately; when the intro completes, `_openHome()` awaits `AppBootstrap.ready` before navigating.
4. `_initializeApp()` performs, in order:
   - `SharedPreferences.getInstance()`.
   - Configure `AdhkarScheduleStore.instance.onScheduleChanged` to call `AdhkarNotificationScheduler.apply`; `await adhkarSchedule.load()`.
   - `AdhkarNotificationScheduler.instance.apply(adhkarSchedule)` in try/catch.
   - `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`; set `FirebaseFirestore.instance.settings = Settings(persistenceEnabled: true)`.
   - `AdhkarLoader(database: AppDatabase.instance).loadIfNeeded()` in try/catch (opens/creates `mujahid.sqlite` on first query).
   - `QuranLoader(database: AppDatabase.instance).loadIfNeeded()` in try/catch.
   - `AdhkarCompletionStore.instance.load()` (reads/purges/rewrites `adhkar_completed_at_v1`).
   - `RoutineSettingsStore.instance.load()`.
   - If routine reminders are enabled: check notification permission; if allowed `unawaited(RefreshRoutineReminders()(enabled: true))`; otherwise disable setting and call `RefreshRoutineReminders()(enabled: false)`.
   - `AppBootstrap.connectToEmulatorsIfEnabled()` in debug with the dart-define flag.
5. `GoRouter` refresh stream and Firestore repositories await `AppBootstrap.ready`; `SplashPage` waits for it before routing.

Because `AppDatabase` is lazy, the file is not opened by merely constructing `AppDatabase.instance`; however, the startup loaders execute queries during `_initializeApp`, so a normal production startup opens/creates `mujahid.sqlite` before the home screen is entered. If a loader throws (e.g. malformed asset/IO error), its error is caught and logged, the app continues, and later content reads return empty/fallback behavior (Adhkar repository returns `[]`).

### 7.2 Runtime and app resume

- Any Drift query on `AppDatabase.instance` triggers lazy resolution/opening once; the database remains open for the process.
- On Android, the separate hadith database is copied on first `HadithRepositoryProvider.instance` use or first repository query, then each query opens/closes its own read-only SQLite connection. In widget tests, the asset is loaded via `rootBundle`.
- On app resume (`MujahidApp` implements `WidgetsBindingObserver`):
  - `AdhkarCompletionStore.instance.purgeExpired()` removes entries ≥24 hours old, persists, and notifies listeners; `AdhkarSessionStore` resets expired completed dhikrs.
  - If `AdhkarScheduleStore` is loaded, `AdhkarNotificationScheduler.apply(schedule)` is called unawaited (with error logging) to reconcile alarms/schedules.
  - `IntelligentRemindersInfoPage` and `RoutineEnableController` also observe resume to handle notification-permission return flow.
  - Other feature cubits/pages have lifecycle observers for timers/notifications, but they do not rewrite the local database schema/data beyond feature-specific refresh behavior.
- Writes happen synchronously/immediately per user action:
  - Adhkar completions and schedule → SharedPreferences on action; schedule change also invokes Android channel.
  - Tasbih style/history → SharedPreferences on toggle/save/clear.
  - Quran reader position/settings/bookmarks/etc. → SharedPreferences on actions/timers/pickers; wird toggle writes prefs list and routine event.
  - Prayer checks, reminder settings, governorate, qibla cache → SharedPreferences on actions; reminder schedule changes invoke Android channel.
  - Journey/Challenge → Firestore SDK writes (batched/merge); Firestore persists pending writes/cache locally when enabled.
  - Hadith → immutable read-only copy (no write path after initial copy).

### 7.3 Expiry, caps, and retention

| Data | Retention / cap | Cleanup behavior |
| --- | --- | --- |
| Adhkar completions (`adhkar_completed_at_v1`) | 24 hours per dhikr | Purged on load, on `isCompleted` check, on app resume, and explicitly via `purgeExpired` |
| Tasbih history (`good_deeds_tasbih_history_v1`) | Max 200 entries | Newest-first; `add` trims beyond 200; `clear` removes key |
| Fajr local history (`fajr_local_history`) | Max 500 entries | Flutter `addHistory` and native `appendHistory` keep newest 500; `clearHistory` removes key |
| Qibla cached location | Marked recent for 24h | `isRecent()` checks age; no automatic storage deletion found |
| Routine events (`routine_events`) | No retention policy in production | `purgeBefore` exists but no production caller found; grows with completions |
| Quran completed wird days (`quran.reader.completedWirdDays`) | String list of `yyyy-MM-dd` days; no cap/pruning found | Cleared when khatma days change (`_setKhatmaDays` writes empty list), else accumulates |
| Prayer check keys (`prayer_check_*`) | One boolean per date×prayer; no cap found | No cleanup of old dates found |
| Firestore SDK cache | Managed by Firestore SDK, `persistenceEnabled: true` | Not directly controlled by app database code |

### 7.4 Uninstall / process behavior (platform-level note)

No app code deletes `mujahid.sqlite`, `hadith_v4.sqlite`, or preference entries on logout. Standard platform behavior applies: uninstall clears app-private documents and preferences; reinstall starts empty locally while Firestore account data remains server-side (and is re-downloaded when signed in). Active in-memory sessions, theme mode, and mock AI conversations are lost whenever the process/route state is destroyed, regardless of uninstall.

---

## 8. Local vs remote data

### 8.1 Authoritative storage by category

| Storage layer | Location / owner | Data kept there | Sync / remote relationship |
| --- | --- | --- | --- |
| Drift SQLite | `<app documents>/mujahid.sqlite`; `AppDatabase` | `adhkar` (integrity copy of bundled JSON), `local_metadata` (content versions), `quran_surahs`/`quran_ayahs` (copy of bundled Quran JSON; not used by production reader), `routine_events` (local completion metadata), `throwaway_entries` (unused) | Local only; no upload/backup/sync to Firestore or server |
| Separate SQLite copy | `<app documents>/hadith_v4.sqlite`; `AssetHadithRepository` | Read-only copy of bundled `assets/data/hadith.sqlite` (450 hadiths + books + FTS index + metadata) | Local asset copy only; never synced |
| Flutter SharedPreferences | App-private preference store managed by `shared_preferences`; on Android legacy backend file `FlutterSharedPreferences` with `flutter.` key prefix | Adhkar completion/schedule; all Quran reader state/settings; Tasbih style/history; routine enable flag; prayer settings/tracker/governorate/qibla cache; Fajr profile cache/local lists/history; onboarding/self-discipline flags | Local only. **Exception:** Fajr profile fields (`username`, `displayName`, `photoUrl`) are a local cache of server data from `ensureFajrProfile`; no writes back from prefs to Firestore. No general prefs sync/backup implemented |
| Android-native SharedPreferences | Separate files: `adhkar_native_schedule`, `floating_adhkar`, `prayer_alarm_schedule`, `fajr_local_call_alarms`, `MusicDetectionPrefs`, `MusicNotificationActions`; plus direct access to `FlutterSharedPreferences` keys `flutter.quran.reader.audioReciter`, `flutter.fajr_local_history` | Alarm schedules/due timestamps, floating dhikr items, prayer alarm times/voices/volume, Fajr call alarm records/history append, music monitoring setup/selected surah/actions | Local device state for background services; not synced |
| Bundled assets | Flutter asset bundle inside app package | `assets/data/adhkar.json`, `assets/data/quran_uthmani.json`, `assets/quran/quran-uthmani.xml`, `assets/quran/quran-data.xml`, `assets/data/hadith.sqlite`, Quran/adhan audio, fonts/images | Shipped with build; updated only by app release (or content version reload for imported JSON) |
| Firestore | Firebase project `mujahid-d69ae`; Firestore SDK with disk persistence enabled | Auth/account data, `users/{uid}/journeys/{journeyId}` + day records, `users/{uid}/challenges/{challengeId}` + task records, Fajr companions collections (`users`, `friendRequests`, `friendships`, `userBlocks`, `fajrGroups`, `groupInvitations`, `fajrInviteCodes`, `fajrSchedules`, `fajrTriggers`, `fajrLocalTriggers`, `fajrSessions`, `usernames`, `devices`), etc. | Remote authoritative for Journey/Challenge/Fajr; SDK queues offline writes and replays later; local Firestore cache is separate from `mujahid.sqlite` |
| Cloud Functions | Firebase Functions region `europe-west1` (functions in `functions/src/index.ts`) | Fajr profile/friend/group/invite/schedule/session mutations; scheduled trigger processing and history pruning | Server-side mutation layer writing Firestore; app invokes callables through `FajrCompanionsRepositoryImpl` |
| Remote HTTP | `quranenc.com/api/v1`; `cdn.mp3quran.net` | QuranEnc translation/tafsir catalogs and per-ayah passages; mp3quran recitation audio files | Fetched on demand; QuranEnc content not cached locally (only edition keys stored); audio streamed; failures surface to caller/no silent substitution |
| In-memory only | Dart objects / `ChangeNotifier`/`ValueNotifier` | Active Adhkar category sessions/counters; active Tasbih session (dhikr/target/count/sessionId/startedAt); theme mode (`AppThemeController.mode`); mock AI assistant conversations/reports (`MockAssistantDataSource`); transient UI/loading state | Lost on process/route disposal; no persistence |

Firestore security rules and indexes in the repo exist at `firestore.rules` and `firestore.indexes.json`; indexes include composite indexes for `journeys` (`endedAt ASC, startedAt DESC`) and `challenges` (`status ASC, startedAt DESC`) plus Fajr query indexes.

### 8.2 Explicit local/remote boundaries by feature

- **Journey** — Cloud Firestore only. The repository documentation explicitly says all writes go through the Firestore SDK, which queues/replays offline writes; there is no custom sync layer and no local Drift/prefs copy of journeys or day records.
- **Challenge** — Cloud Firestore only for challenge/task data; same SDK offline queue semantics. The `music` sub-challenge state (`self_discipline_active`) is device-local SharedPreferences/native state, not Firestore challenge data.
- **Adhkar** — Bundled JSON is imported into Drift locally; completion/schedule state is device-local; routine events stay local; notifications are local/platform alarms. No Firestore/backend integration for adhkar progress.
- **Tasbih** — Entirely local (SharedPreferences + Drift routine event + memory). No remote storage.
- **Routine learner** — Entirely local learning/notification logic over `routine_events` and prefs; info page states learning happens on device and habit history is not sent to a server.
- **Quran** — Quran text is offline from Tanzil XML assets; reader settings/progress/bookmarks/etc. are local prefs; QuranEnc translations/tafsir and mp3quran audio require network; no user Quran state is synced to Firestore.
- **Hadith** — Bundled read-only SQLite copied locally; no network/remote database.
- **Prayer / Qibla** — Device-local prefs plus native alarm scheduling; prayer calculations are local (no remote prayer API found in these paths).
- **Fajr companions** — Firestore + Cloud Functions remote; profile and local call-list state cached/locally stored in prefs, native history is local only. No bidirectional sync of local lists/history to Firestore observed.
- **Adhkar floating overlay** — Dormant UI, but native service reads local native prefs and local hardcoded fallback strings; not connected to Drift content.

---

## 9. Integrity and reliability

### 9.1 Mechanisms present

- **Transactional content replacement**: `AdhkarLoader` and `QuranLoader` wrap delete + batch insert + metadata upsert in `database.transaction(...)`. A parse failure happens before the delete/insert transaction, so existing content and old metadata remain on parse errors.
- **Idempotent startup import**: matching `local_metadata` version short-circuits with no DB writes. Version bump triggers full replacement; duplicate row inserts are prevented by PKs and delete-first inside transaction.
- **Quran dataset validation**: the Drift JSON loader enforces exactly 114 surahs, non-empty verses per surah, integer verse IDs with non-empty text, and exactly 6,236 ayahs total; the production XML catalog additionally validates ordered surahs, verse sequences and counts (including metadata count agreement), 604 page anchors, 30 juz anchors, and 240 quarter anchors (from which 60 hizb anchors are derived), rejecting inconsistent/incomplete data.
- **Adhkar validation**: JSON list/shape/type validation; asset has 299 unique IDs and 14 categories; loader does not itself assert expected count.
- **Routine event idempotency**: `insertOnConflictUpdate` on deterministic `id`; repeated writes for the same session/date update the row rather than duplicate it.
- **Drift lazy open**: no filesystem/DB access until first query; background isolate created via `NativeDatabase.createInBackground`; tests use isolated in-memory databases.
- **Read-only hadith access**: copied asset opened with SQLite read-only mode and `PRAGMA query_only=ON`; connection closed after each query; FTS exceptions caught and fallback LIKE query used; malformed grades JSON would throw in mapping (not guarded).
- **Firestore write consistency**: Journey start/Challenge start atomically close previous + create new using one batch; day/task records use deterministic IDs and `merge: true` for idempotent retries; malformed remote docs return null instead of crashing streams.
- **SharedPreferences parsing guards**: `AdhkarCompletionStore` ignores corrupt JSON via `FormatException`; `TasbihHistoryStore` returns empty on malformed JSON and logs other persistence errors; `AdhkarScheduleStore` resets defaults on corrupt/unparseable JSON and catches load errors; `FajrLocalStore` catches `FormatException` and returns empty lists; `PrayerReminderSettings` clamps volume and falls back defaults; `CachedQiblaLocation` validates coordinate ranges.
- **Notification/background resilience (Android)**: Adhkar native scheduler stores config signature and next due timestamps in native prefs, reschedules on boot (`AdhkarReminderBootReceiver`) and app resume; schedule store rolls back on persistence/apply failure; Prayer native scheduler stores schedules and restores alarms; Fajr native alarms store pending call records.
- **Session expiry**: Adhkar completions expire after 24h and are purged at load/resume/check; active sessions reset expired dhikrs.

### 9.2 Confirmed issues, gaps, and observed risks

1. **Stale schema/content documentation**: `lib/core/database/README.md` states schemaVersion `1` (actual `4`) and claims bookmarks/last-read live in SQLite (they are SharedPreferences). `lib/features/quran/README.md` states Drift v3 and “No screen displays this yet” despite v4 and production XML reader; `LICENSE_ADHKAR.md` states 302 entries while asset has 299. See §6.4.
2. **Stale tests currently failing**: `test/core/database/app_database_migration_test.dart` and `test/features/adhkar/data/drift_adhkar_repository_test.dart` still expect 302 Adhkar rows (and repository test expects 41 morning items; current morning count is 22). This causes `flutter test test/core/database` and the adhkar repository test file to fail against current assets.
3. **Dead/demo Drift Quran path still loaded at startup**: `main.dart` imports the 1.55 MB Quran JSON into SQLite via `QuranLoader` on every fresh install/version bump, but production `QuranPage` never reads those tables; only `QuranDemoWidget` and tests use `DriftQuranRepository`. The JSON tables store `NULL` page/juz/rub_id and `sajda=false` even though the production XML metadata has navigation anchors. This adds startup work/disk usage and creates two parallel Quran data sources (JSON in Drift vs XML directly).
4. **No declared foreign keys/indexes in Drift**: `quran_ayahs.surah_id` has no FK constraint; `routine_events` has no index on `occurredAt`/`activityType` despite queries ordering/filtering by them; unknown `activityType` rows are silently ignored on load. `occurredAt` Unix-seconds precision can collapse sub-second ordering.
5. **Unbounded `routine_events`**: `purgeBefore` exists and is implemented but no production caller; `GetRoutinePatterns` loads all events every refresh and `LearnRoutinePatterns` groups all in memory. Routine info page reads patterns whenever opened/toggled.
6. **Routine event writes can be fire-and-forget**: Adhkar `onSessionCompleted` callback and Tasbih `_recordRoutineEvent` invoke async DB writes without `await`/error handling; a failure or quick process death can lose the completion event silently. (Quran wird awaits its write in `_toggleWirdComplete`.)
7. **Quran wird unchecking leaves routine event**: `QuranWirdStore.toggle` removes the date from prefs but does not delete the corresponding `routine_events` row; marking again updates same date ID (overwriting occurredAt/count). Routine learner may retain evidence of a day the user unchecked.
8. **Adhkar content mismatch between docs/backup/tests and live asset**: 299 live vs 302 in `LICENSE_ADHKAR.md`/two tests; `adhkar.bak.json` 318; old 49/7 references. Loader has no expected row-count check, so a truncated valid JSON could import silently and break UI expectations/tests.
9. **Hadith copy/update behavior**: `_ensureDbFile` only checks file existence of `hadith_v4.sqlite`; if a previous copy is corrupt/stale, it is reused (versioning only occurs by changing filename in code). Search loads all rows into Dart on each query (fine at 450 rows, O(n) memory/CPU if dataset grows). Declared `REFERENCES` is not enforced by runtime pragma (read-only/joins compensate today).
10. **No content caching for remote QuranEnc**: translations/tafsir require network every time unless UI keeps transient in-memory state; errors are not silently substituted. Reader edition selection is persisted, but fetched passages/tafsir text are not in SQLite/SharedPreferences.
11. **Preference state is spread across many direct call sites and two storage systems**: multiple keys are managed directly inside pages/stores without a single schema/migration layer; no automated migration/versioning for prefs besides ad-hoc flags (`prayer_adhan_voice_migrated_v1`). Old `prayer_check_*` and `quran.reader.completedWirdDays` entries have no pruning found. Native Android code directly reads/writes `FlutterSharedPreferences` keys (`flutter.quran.reader.audioReciter`, `flutter.fajr_local_history`), coupling to the legacy shared_preferences key prefix/file layout.
12. **No production close**: `AppDatabase.instance` is never closed; fine for a process-wide singleton, but no explicit shutdown/checkpoint hook exists. Tests properly close their instances.
13. **Stale migration test coverage**: migration test only covers a simulated v2→v3 call and not actual file-based Drift opening/migration or v3→v4; no v1→v4 or downgrade/onDelete behavior tests.
14. **In-memory-only feature state**: theme mode, active adhkar session progress, tasbih active count, and AI conversations are lost on process death/route disposal; tasbih history is only saved when user taps save. This is deliberate per code comments for some (e.g. custom tasbih controller says leaving starts fresh), but should be considered in UX expectations.

### 9.3 Recommendations (not implemented; documentation only)

- Fix stale tests/docs or make expected content counts derive from asset/loader metadata; add a loader assertion/metadata field for expected content counts if 299 is required.
- Decide whether Drift Quran tables should be used by production or removed/deprioritized; if retained, populate/verify navigation fields and avoid loading duplicate JSON into SQLite at startup if only XML is read.
- Add Drift indexes/constraints as needed (`routine_events(occurredAt)`, `(activityType, occurredAt)`, FK/trigger validation if desired); schedule a production caller for `purgeBefore` (with a clear retention window) or remove unused API.
- Await/handle routine event writes and consider deleting/updating the Quran wird routine event when a day is unchecked.
- Update `lib/core/database/README.md`, `lib/features/quran/README.md`, `LICENSE_ADHKAR.md`, and stale tests to match current schema/data.
- Add tests for v3→v4/hadith copy edge cases/corrupt preferences/QuranEnc failure paths; avoid direct native access to Flutter internal preference key prefixes where possible.

---

## 10. Complete file map

### 10.1 Core database / bootstrap / notifications

| Path | Responsibility |
| --- | --- |
| `lib/core/database/app_database.dart` | Drift database class, `ThrowawayEntries`, lazy/in-memory constructors, schema v4, migration strategy |
| `lib/core/database/app_database.g.dart` | Generated Drift table/companion/data code (do not hand-edit) |
| `lib/core/database/tables/adhkar_table.dart` | `adhkar` table definition |
| `lib/core/database/tables/local_metadata_table.dart` | `local_metadata` key/value table |
| `lib/core/database/tables/quran_surahs_table.dart` | `quran_surahs` table |
| `lib/core/database/tables/quran_ayahs_table.dart` | `quran_ayahs` composite-key table + `sajda` default/check |
| `lib/core/database/tables/routine_events_table.dart` | `routine_events` table |
| `lib/core/database/adhkar_loader.dart` | Adhkar JSON import/versioning (`assets/data/adhkar.json`, version 6) |
| `lib/core/database/quran_loader.dart` | Quran JSON import/validation/versioning (`assets/data/quran_uthmani.json`, version 1) |
| `lib/core/database/README.md` | Developer notes (stale schemaVersion `1` claim; see §6.4) |
| `lib/main.dart` | Startup sequence, loader invocation, Firebase/Firestore persistence, prefs/routine init |
| `lib/app/app_bootstrap.dart` | `AppBootstrap.ready` future and debug emulator connection |
| `lib/app/mujahid_app.dart` | App root, lifecycle observer (resume purge/schedule refresh), MethodChannel route handling, theme wiring |
| `lib/app/router/app_router.dart` | Routes for Quran, hadith, adhkar, journey, challenge, etc. |
| `lib/app/router/go_router_refresh_stream.dart` | Await `AppBootstrap.ready` before auth reset |
| `lib/core/notifications/adhkar_notification_scheduler.dart` | Android MethodChannel bridge for adhkar notification schedule |
| `lib/core/notifications/routine_notification_scheduler.dart` | Local notification scheduler for learned routine reminders |
| `lib/features/intelligent_reminders/data/local/prayer_quiet_windows_provider.dart` | Computes prayer quiet windows used when scheduling routine reminders |

### 10.2 Adhkar

| Path | Responsibility |
| --- | --- |
| `lib/features/adhkar/domain/repositories/adhkar_repository.dart` | Read-only Adhkar repository interface |
| `lib/features/adhkar/domain/entities/` | Adhkar category/dhikr entities |
| `lib/features/adhkar/data/repositories/drift_adhkar_repository.dart` | Drift read-only implementation, grouping/slug/ordering/derived metadata |
| `lib/features/adhkar/data/repositories/adhkar_repository_provider.dart` | Static provider with test override |
| `lib/features/adhkar/presentation/state/adhkar_completion_store.dart` | 24-hour completion JSON in SharedPreferences |
| `lib/features/adhkar/presentation/state/adhkar_schedule_store.dart` | Reminder schedule JSON in SharedPreferences |
| `lib/features/adhkar/presentation/state/adhkar_session_store.dart` | In-memory per-category sessions; routine event recording |
| `lib/features/adhkar/presentation/state/adhkar_session_controller.dart` | In-memory tap/counter/session logic |
| `lib/features/adhkar/presentation/pages/` | Categories/session/dhikr/completion pages calling `AdhkarRepositoryProvider` |
| `lib/features/adhkar/presentation/widgets/floating_adhkar_panel.dart` | Dormant floating panel not mounted in current UI |
| `android/app/src/main/kotlin/com/example/mujahid/AdhkarReminderReceiver.kt` | Native alarm scheduler/receiver + boot receiver; `adhkar_native_schedule` prefs |
| `android/app/src/main/kotlin/com/example/mujahid/FloatingDhikrService.kt` | Android overlay service; `floating_adhkar` prefs, reads schedule prefs |

### 10.3 Tasbih / Good Deeds

| Path | Responsibility |
| --- | --- |
| `lib/features/good_deeds/presentation/pages/good_deeds_page.dart` | Counter UI, style pref, history save/clear, routine event recording |
| `lib/features/good_deeds/presentation/state/custom_tasbih_controller.dart` | In-memory session/controller |
| `lib/features/good_deeds/presentation/state/tasbih_history_store.dart` | SharedPreferences JSON history (max 200) |
| `lib/features/good_deeds/presentation/widgets/` | Bead strand, progress ring, digital counter, history sheet UI |
| `test/features/good_deeds/` | Tasbih widget/controller/store tests (separate from core database tests) |

### 10.4 Routine / Intelligent Reminders

| Path | Responsibility |
| --- | --- |
| `lib/features/intelligent_reminders/domain/entities/routine_activity_type.dart` | `adhkar`/`tasbih`/`quran` enum values |
| `lib/features/intelligent_reminders/domain/entities/routine_completion_event.dart` | Event entity |
| `lib/features/intelligent_reminders/domain/entities/routine_pattern.dart` | Learned pattern entity |
| `lib/features/intelligent_reminders/domain/entities/routine_reminder_candidate.dart` | Schedule candidate |
| `lib/features/intelligent_reminders/domain/entities/prayer_quiet_window.dart` | Quiet-window entity |
| `lib/features/intelligent_reminders/domain/repositories/routine_event_repository.dart` | Repository interface (`record`, `load`, `purgeBefore`) |
| `lib/features/intelligent_reminders/data/repositories/drift_routine_event_repository.dart` | Drift implementation over `routine_events` |
| `lib/features/intelligent_reminders/data/local/routine_settings_store.dart` | `intelligent_reminders_enabled_v1` SharedPreferences flag |
| `lib/features/intelligent_reminders/domain/use_cases/record_routine_completion.dart` | Adhkar/Tasbih/Quran session event helpers |
| `lib/features/intelligent_reminders/domain/use_cases/get_routine_patterns.dart` | Load events + learner |
| `lib/features/intelligent_reminders/domain/use_cases/learn_routine_patterns.dart` | Deterministic pattern learning (5 events/3 days/30-min buckets) |
| `lib/features/intelligent_reminders/domain/use_cases/plan_routine_reminders.dart` | Reminder candidate planning (see tests) |
| `lib/features/intelligent_reminders/domain/use_cases/refresh_routine_reminders.dart` | Pattern load + scheduler refresh/cancel |
| `lib/features/intelligent_reminders/presentation/state/routine_enable_controller.dart` | Permission/enable flow |
| `lib/features/intelligent_reminders/presentation/pages/intelligent_reminders_info_page.dart` | Routine info/settings UI, displays patterns |
| `lib/features/intelligent_reminders/presentation/widgets/intelligent_reminders_settings_tile.dart` | Settings tile/toggle lifecycle handling |
| `lib/features/intelligent_reminders/presentation/widgets/routine_notification_permission_sheet.dart` | Permission sheet UI |

### 10.5 Quran

| Path | Responsibility |
| --- | --- |
| `lib/features/quran/presentation/pages/quran_page.dart` | Production reader: XML catalog, prefs keys, QuranEnc, audio, wird; `routineRecorder` injection |
| `lib/features/quran/data/repositories/tanzil_quran_repository.dart` | `QuranCatalog` XML loader/validator/cache, search/location helpers |
| `lib/features/quran/data/repositories/quranenc_content_repository.dart` | QuranEnc HTTP client (translations/tafsir; no cache) |
| `lib/features/quran/data/repositories/drift_quran_repository.dart` | Read-only Drift Quran repository (demo/tests only) |
| `lib/features/quran/domain/repositories/quran_repository.dart` | Quran repository interface/contract |
| `lib/features/quran/domain/entities/quran_surah.dart`, `quran_ayah.dart` | Domain entities |
| `lib/features/quran/presentation/state/quran_progress_store.dart` | Last page/surah prefs keys |
| `lib/features/quran/presentation/state/quran_wird_store.dart` | Completed wird days prefs + routine event |
| `lib/features/quran/presentation/widgets/quran_demo_widget.dart` | Drift demo widget (Al-Fatihah), explicitly temporary |
| `lib/features/quran/data/services/quran_recitation_catalog.dart` | Six verified reciters + mp3quran URL construction |
| `lib/features/quran/data/services/quran_recitation_matcher.dart` | Recitation matching helper |
| `lib/features/quran/data/services/quran_daily_reminder_service.dart` | Daily wird local notification service |
| `lib/features/quran/quran_attribution.dart` | Tanzil attribution constants/notices |
| `lib/features/quran/README.md`, `lib/features/quran/data/README.md`, `assets/quran/README.md` | Quran data/offline documentation (some stale version/usage statements) |

### 10.6 Hadith

| Path | Responsibility |
| --- | --- |
| `lib/features/hadith/data/repositories/asset_hadith_repository.dart` | Read-only copied SQLite repository + Dart/FTS/LIKE search |
| `lib/features/hadith/data/repositories/hadith_repository_provider.dart` | Asset load + cached production repository + test override |
| `lib/features/hadith/domain/repositories/hadith_repository.dart` | Repository interface |
| `lib/features/hadith/domain/entities/hadith.dart` | Hadith/book/grade entities |
| `lib/features/hadith/domain/hadith_daily.dart` | Deterministic daily hadith index |
| `lib/features/hadith/presentation/pages/hadith_collection_page.dart`, `hadith_detail_page.dart` | UI consumers via provider |
| `assets/data/hadith.sqlite` | Bundled read-only SQLite asset |

### 10.7 Journey / Challenge / Prayer / Fajr / other preferences

| Path | Responsibility |
| --- | --- |
| `lib/features/journey/data/remote/journey_firestore_mapper.dart` | Firestore paths/fields/status mapping for Journey |
| `lib/features/journey/data/repositories/firestore_journey_repository.dart` | Firestore-only implementation with batch/merge writes and `AppBootstrap.ready` gate |
| `lib/features/challenge/data/remote/challenge_firestore_mapper.dart` | Firestore paths/fields/task keys/source mapping for Challenge |
| `lib/features/challenge/data/repositories/firestore_challenge_repository.dart` | Firestore-only implementation with deterministic task IDs/batch/merge |
| `lib/features/challenge/presentation/pages/music_challenge_page.dart` | `self_discipline_active` prefs + native music platform actions |
| `lib/features/challenge/data/music_detection_platform.dart` | MethodChannel bridge (`com.example.mujahid/music_detection`) to native music-monitoring prefs/service |
| `android/app/src/main/kotlin/com/example/mujahid/MusicDetectionListener.kt` | `MusicDetectionPrefs` usage (`monitoring_enabled`, `selected_surah`, `last_message`) |
| `android/app/src/main/kotlin/com/example/mujahid/MainActivity.kt` | Method channels for adhkar/floating/prayer/music/Fajr/contact picker; `MusicDetectionPrefs`, `MusicNotificationActions`, `adhkar_native_schedule` access |
| `android/app/src/main/kotlin/com/example/mujahid/PrayerAlarmScheduler.kt` | `prayer_alarm_schedule` native prefs and AlarmManager scheduling |
| `android/app/src/main/kotlin/com/example/mujahid/PrayerNextNotification.kt` | Reads `prayer_alarm_schedule.times` for ongoing next-prayer notification |
| `android/app/src/main/kotlin/com/example/mujahid/PrayerAlarmReceiver.kt`, `PrayerPlaybackService.kt`, `PrayerScheduleBootReceiver.kt` | Alarm delivery/playback/boot restore |
| `android/app/src/main/kotlin/com/example/mujahid/FajrCallAlarm.kt` | `fajr_local_call_alarms` records + direct `FlutterSharedPreferences` `flutter.fajr_local_history` append |
| `android/app/src/main/kotlin/com/example/mujahid/QuranStreamCatalog.kt` | Reads `FlutterSharedPreferences` `flutter.quran.reader.audioReciter` for playback URL |
| `lib/features/prayer/data/prayer_reminder_settings.dart` | Prayer reminder prefs model/load/save/migration |
| `lib/features/prayer/data/prayer_tracker.dart` | Per-day prayer check prefs |
| `lib/features/prayer/data/cached_qibla_location.dart` | Qibla location prefs cache |
| `lib/features/prayer/data/prayer_notification_service.dart` | Local notification scheduling + Android prayer alarm MethodChannel |
| `lib/features/fajr_companions/data/repositories/fajr_companions_repository_impl.dart` | Firestore/Cloud Functions client + profile prefs cache |
| `lib/features/fajr_companions/data/local/fajr_local_store.dart` | Local lists/history JSON in SharedPreferences |
| `lib/features/fajr_companions/data/local/fajr_local_platform.dart` | MethodChannel calls for local contact-call scheduling |
| `lib/features/onboarding/presentation/pages/onboarding_page.dart` | `onboarding_completed` pref write |
| `lib/features/home/presentation/pages/home_page.dart` | Reads `self_discipline_active`; daily hadith via provider |
| `lib/app/theme/theme_controller.dart` | In-memory `ThemeMode` notifier (no persistence) |
| `lib/features/ai_assistant/data/local/mock_assistant_data_source.dart` | In-memory mock conversations/reports (no persistence) |

### 10.8 Remote/config assets (for boundary understanding)

| Path | Responsibility |
| --- | --- |
| `assets/data/adhkar.json` | 299-entry Adhkar source imported into Drift |
| `assets/data/quran_uthmani.json` | 114 surah/6,236 ayah source imported into Drift (demo/tests) |
| `assets/quran/quran-uthmani.xml`, `assets/quran/quran-data.xml` | Production offline Quran text + structural metadata |
| `assets/data/hadith.sqlite` | Bundled read-only hadith SQLite asset |
| `firestore.rules` | Security rules for Firestore collections including journeys/challenges/Fajr |
| `firestore.indexes.json` | Composite Firestore indexes including journeys/challenges |
| `functions/src/index.ts`, `functions/src/common.ts` | Fajr callable/function logic (region `europe-west1`, scheduled triggers/pruning) |
| `.firebaserc`, `firebase.json`, `lib/firebase_options.dart` | Firebase project `mujahid-d69ae`, Firestore/Auth emulator ports, generated platform config |
| `LICENSE_ADHKAR.md` | Adhkar attribution/licence text (stale 302 count and `ap-5` mention) |

### 10.9 Tests directly covering persistence

| Path | Coverage |
| --- | --- |
| `test/core/database/app_database_test.dart` | Native in-memory SQLite round-trip via `throwaway_entries` |
| `test/core/database/adhkar_loader_test.dart` | 299 entry load, unique IDs/14 categories, same-version no-op, version-change replacement |
| `test/core/database/app_database_migration_test.dart` | Simulated v2→v3 migration preserves Adhkar and adds Quran tables (currently fails stale 302 expectation) |
| `test/features/adhkar/data/drift_adhkar_repository_test.dart` | Category grouping/order/slugs/mapping/unknown (currently fails one stale 302 assertion) |
| `test/features/quran/data/quran_loader_test.dart` | Quran loader validation/idempotency/transaction behavior |
| `test/features/quran/data/drift_quran_repository_test.dart` | Drift Quran repository surah/ayah reads, ordering/limit/unknown/nulls |
| `test/features/quran/presentation/quran_demo_widget_test.dart` | Drift demo widget rendering/error/empty states |
| `test/features/quran/presentation/state/quran_wird_store_test.dart` | Wird toggle persistence + routine recording |
| `test/features/hadith/data/repositories/asset_hadith_repository_test.dart` | Asset copy/query/daily/search behaviors |
| `test/features/intelligent_reminders/learn_routine_patterns_test.dart` | Pattern thresholds/bucketing/eligibility |
| `test/features/intelligent_reminders/plan_routine_reminders_test.dart` | Reminder planning/limits/quiet windows |
| `test/features/intelligent_reminders/refresh_routine_reminders_test.dart` | Refresh/reschedule/cancel behavior with fake repo |
| `test/features/adhkar/adhkar_completion_store_test.dart` | 24-hour completion persistence/expiry |
| `test/features/adhkar/adhkar_schedule_store_test.dart` | Schedule load/persist/rollback/format (contains stale evening-default expectation per feature audit) |
| `test/features/adhkar/adhkar_session_controller_test.dart` | Session counting/completion/reset |
| `test/features/adhkar/adhkar_flow_test.dart` | Persisted completion check marks/flow |

---

## 11. Developer tracing reference

### 11.1 Quick lookup: “Where is X stored?”

| Need to find/change | Start here |
| --- | --- |
| All Drift table definitions / schema version / migrations | `lib/core/database/app_database.dart` + `lib/core/database/tables/*.dart`; regenerate `app_database.g.dart` with `dart run build_runner build` |
| Database file path / open behavior | `AppDatabase.lazy()` in `lib/core/database/app_database.dart` |
| Adhkar content source/import/version | `lib/core/database/adhkar_loader.dart`; asset `assets/data/adhkar.json`; category order/slug/derived fields in `drift_adhkar_repository.dart` |
| Adhkar completion state | `adhkar_completed_at_v1`; code in `lib/features/adhkar/presentation/state/adhkar_completion_store.dart` |
| Adhkar reminder schedule | `adhkar_schedule_v1` (Flutter) and `adhkar_native_schedule` (Android); `adhkar_schedule_store.dart`, `adhkar_notification_scheduler.dart`, `AdhkarReminderReceiver.kt` |
| Tasbih style/history | `good_deeds.preferred_tasbih_style`, `good_deeds_tasbih_history_v1`; `good_deeds_page.dart`, `tasbih_history_store.dart` |
| Routine events and learning | `routine_events` table; `drift_routine_event_repository.dart`, `record_routine_completion.dart`, `get_routine_patterns.dart`, `learn_routine_patterns.dart`; enable flag in `routine_settings_store.dart` |
| Quran production content | `QuranPage` → `QuranCatalog.load()` in `tanzil_quran_repository.dart`; assets `assets/quran/quran-uthmani.xml`, `quran-data.xml` |
| Quran Drift demo content | `quran_loader.dart`, `quran_surahs`/`quran_ayahs`, `drift_quran_repository.dart`, `quran_demo_widget.dart` |
| Quran reader state/prefs | All `quran.reader.*` constants at top of `quran_page.dart`; `QuranProgressStore`, `QuranWirdStore`; native direct reads in `QuranStreamCatalog.kt`, `FajrCallAlarm.kt` |
| Quran remote translations/tafsir | `quranenc_content_repository.dart` (`https://quranenc.com/api/v1`) |
| Quran audio | `quran_recitation_catalog.dart` (`cdn.mp3quran.net`), audio state in `quran_page.dart`, native `QuranStreamCatalog.kt` |
| Hadith SQLite / copy / search | `asset_hadith_repository.dart`, `hadith_repository_provider.dart`, `assets/data/hadith.sqlite`, runtime copy `<documents>/hadith_v4.sqlite` |
| Journey Firestore layout | `journey_firestore_mapper.dart` (`users/{uid}/journeys/...`, day records); `firestore_journey_repository.dart` |
| Challenge Firestore layout | `challenge_firestore_mapper.dart` (`users/{uid}/challenges/...`, task records); `firestore_challenge_repository.dart` |
| Fajr remote/local split | `fajr_companions_repository_impl.dart` (Firestore/Cloud Functions + profile prefs cache), `fajr_local_store.dart`, `FajrCallAlarm.kt` |
| Prayer/qibla prefs and alarms | `prayer_reminder_settings.dart`, `prayer_tracker.dart`, `cached_qibla_location.dart`, `prayer_notification_service.dart`, `PrayerAlarmScheduler.kt` |
| Startup/bootstrap ordering | `lib/main.dart` (`_initializeApp`), `lib/app/app_bootstrap.dart`, `lib/features/splash/presentation/pages/splash_page.dart` |
| App resume cleanup | `lib/app/mujahid_app.dart` (`didChangeAppLifecycleState`), plus `intelligent_reminders_info_page.dart` |
| In-memory-only state | `AppThemeController.mode`, `AdhkarSessionStore`, `CustomTasbihController`, `MockAssistantDataSource` |

### 11.2 Common development traces

**Add or modify a Drift table**

1. Add/change a `Table` class under `lib/core/database/tables/` (or `app_database.dart`), add it to `@DriftDatabase(tables: [...])`.
2. Regenerate `lib/core/database/app_database.g.dart` with `dart run build_runner build --delete-conflicting-outputs` (do not hand-edit).
3. Bump `schemaVersion` in `AppDatabase` and add an `if (from < N) await m.createTable(...)` branch in `onUpgrade`; never edit an existing column without a migration/backfill.
4. Add/update tests under `test/core/database/`; `flutter test test/core/database` (note current stale 302 failure in migration test).
5. If content is imported from an asset, add/update loader validation and bump the corresponding content version constant; content reload uses `local_metadata`, not schema version.

**Trace Adhkar content from asset to UI**

`assets/data/adhkar.json` → `AdhkarLoader.loadIfNeeded()` (startup `main.dart`, metadata `adhkar_content_version=6`) → `adhkar` table → `AdhkarRepositoryProvider.instance` → `DriftAdhkarRepository.getCategories()/getCategory()` (slug mapping/order/derived title) → `AdhkarCategoriesPage` / `AdhkarSessionPage` / `AdhkarDhikrPage` / `AdhkarCompletionPage`.

**Trace an Adhkar completion**

Tap dhikr → `AdhkarSessionController` marks completed → `AdhkarCompletionStore.markCompleted(dhikrId)` writes JSON map to `adhkar_completed_at_v1` (24h expiry) → on whole-session completion, `AdhkarSessionStore.onSessionCompleted` calls `RecordRoutineCompletion.adhkarSession(...)` → `DriftRoutineEventRepository.record` inserts/upserts `routine_events` row (`id=adhkar:<categoryId>:<startedAtMicros>`, `activityType=adhkar`, `activityKey=<categoryId>`). On resume, `MujahidApp` calls `purgeExpired` and resets expired session marks via listener.

**Trace a Tasbih session**

Enter text/target in `GoodDeedsPage` → `CustomTasbihController.start` creates in-memory id `tasbih:<startedAtMicros>` → taps increment in memory only → finite completion or save-to-history triggers `_recordRoutineEvent()` once → `RecordRoutineCompletion.tasbihSession` → `routine_events` row (`activityType=tasbih`, `activityKey=tasbih`, `count`). Save also prepends `TasbihHistoryEntry` JSON to `good_deeds_tasbih_history_v1` (max 200). Style changes write `good_deeds.preferred_tasbih_style`. No Drift read occurs.

**Trace routine learning and reminders**

`routine_events` rows (written by Adhkar/Tasbih/Quran) → `GetRoutinePatterns()` → `DriftRoutineEventRepository.load()` (all rows ordered `occurredAt DESC`) → `LearnRoutinePatterns` (per type, strongest `activityKey`, 30-min bucket, min 5 events/3 distinct days) → `IntelligentRemindersInfoPage` display and `RefreshRoutineReminders` → `RoutineNotificationScheduler.reschedule` (respecting prayer quiet windows and notification permission). Enable flag is `intelligent_reminders_enabled_v1`; startup `main.dart` may auto-refresh or disable if permission missing.

**Trace production Quran reading**

`QuranPage.initState` → `QuranCatalog.load()` (`tanzil_quran_repository.dart`) reads/parses XML from `assets/quran/` and caches statically in memory → prefs `quran.reader.*` load saved page/surah/settings/bookmarks/etc. → user opens surah/ayah → translations/tafsir via `QuranEncContentRepository`; audio via `QuranReciter.audioForSurah` + `AudioPlayer` → settings/actions write back to prefs. Marking daily wird complete calls `QuranWirdStore.toggle` → writes `quran.reader.completedWirdDays` and records `routine_events` (`quran-wird-<date>`, `activityKey=khatma:<days>`). Drift Quran tables are not touched.

**Trace Hadith access**

`HadithRepositoryProvider.instance` loads `assets/data/hadith.sqlite` via `rootBundle` once → creates `AssetHadithRepository` → first query checks/writes `<documents>/hadith_v4.sqlite` if missing → each query opens read-only sqlite3 connection, `PRAGMA query_only=ON`, runs SQL, closes. Detail/list/home daily use repository methods; search uses Dart normalized filter over all rows then FTS5/LIKE fallback.

**Trace Journey/Challenge writes**

`JourneyCubit`/`ChallengeCubit` (after auth) → `FirestoreJourneyRepository`/`FirestoreChallengeRepository`, which awaits `AppBootstrap.ready` on first call → mapper builds exact paths/fields → batches/merge updates go to Firestore SDK; `FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true)` provides SDK local cache/offline queue. No Drift/prefs writes for these entities.

**Trace Android-native state**

- Adhkar reminders: Dart `AdhkarScheduleStore` persists `adhkar_schedule_v1` → `AdhkarNotificationScheduler.apply` invokes `com.example.mujahid/adhkar_reminders#configure` → `AdhkarReminderScheduler.configure` writes `adhkar_native_schedule` and schedules AlarmManager broadcasts; `AdhkarReminderReceiver` delivers and schedules next; boot receiver restores.
- Prayer reminders: `PrayerReminderSettings.save` + `PrayerNotificationService.schedulePrayerReminders` → `com.example.mujahid/prayer_alarms` → `PrayerAlarmScheduler` persists `prayer_alarm_schedule` and schedules native alarms/notifications.
- Quran audio native reading: `QuranStreamCatalog.url` reads `FlutterSharedPreferences` key `flutter.quran.reader.audioReciter` directly; `FajrCallAlarm.appendHistory` appends to `flutter.fajr_local_history` directly.
- Floating Adhkar: `FloatingDhikrService` reads `adhkar_native_schedule` and saves items to `floating_adhkar`; no mounted UI currently starts it.

### 11.3 Useful grep/verification commands

```bash
# All Drift tables/schema/version
rg -n "class .* extends Table|schemaVersion|@DriftDatabase|MigrationStrategy" lib/core/database

# All SharedPreferences usage
rg -n "SharedPreferences|getString|getBool|getInt|getDouble|setString|setBool|setInt|setDouble|StringList" lib --glob '*.dart'

# All Drift/SQLite/hadith references
rg -n "AppDatabase|mujahid\\.sqlite|hadith_v4\\.sqlite|hadith\\.sqlite|sqlite3" lib --glob '*.dart'

# All routine event writers/readers and migration version keys
rg -n "routine_events|RoutineEvents|RecordRoutineCompletion|uniform|purgeBefore" lib --glob '*.dart'

# Native SharedPreferences access
rg -n "getSharedPreferences|FlutterSharedPreferences|flutter\\.|adhkar_native_schedule|floating_adhkar|prayer_alarm_schedule|fajr_local_call_alarms|MusicDetectionPrefs|MusicNotificationActions" android/app/src/main/kotlin

# Firestore paths / remote endpoints
cat lib/features/journey/data/remote/journey_firestore_mapper.dart
cat lib/features/challenge/data/remote/challenge_firestore_mapper.dart
rg -n "quranenc\\.com|mp3quran\\.net|httpsCallable|onCall|region" lib functions/src

# Run focused persistence tests
flutter test test/core/database
flutter test test/features/adhkar/data/drift_adhkar_repository_test.dart
flutter test test/features/quran/data/drift_quran_repository_test.dart
flutter test test/features/hadith/data/repositories/asset_hadith_repository_test.dart
```

### 11.4 Documentation update checklist

When changing persistence code, update this document and verify:

- schema version + `onUpgrade` branch and fresh `onCreate`; regenerate `app_database.g.dart`;
- content asset path/version key (`adhkar_content_version`, `quran_content_version`) and loader validation;
- all SharedPreferences key names and JSON shapes (noting Flutter vs Android-native owner);
- Firestore path/field strings in the mapper files and `firestore.rules`/`firestore.indexes.json`;
- `lib/core/database/README.md`, `lib/features/quran/README.md`, `LICENSE_ADHKAR.md` stale statements;
- test expectations tied to asset counts/version defaults;
- lifecycle cleanup/resume behavior and native MethodChannel contracts.
