# Local database (Drift / SQLite)

`AppDatabase` is the shared local-only SQLite foundation for content such as
Quran text, bookmarks, last-read position, and adhkar. It is separate from
Firestore, which remains the source for Journey and Challenge.

`AppDatabase.lazy()` does not open the database when created. The file
`<app documents>/mujahid.sqlite` is resolved with `path_provider` and opened
with `NativeDatabase.createInBackground` on the first query. Do not create it
at app start; create it where local data is first needed.

## Add a table

1. Define a `Table` class in `app_database.dart` (or a schema file imported
   here).
2. Add it to the `@DriftDatabase(tables: [...])` list.
3. Generate the companion classes and schema:
   ```bash
   dart run build_runner build
   ```
4. Add or update a round-trip test under `test/core/database/`.

Never hand-edit `app_database.g.dart`; regenerate it.

## Migration note

`schemaVersion` is currently `1`. When changing a table that already exists on
users' devices, bump `schemaVersion` and add an `onUpgrade` step to a
`MigrationStrategy` (for example, create the new table/column and backfill it).
Fresh installs are handled by the default `onCreate`. Do not change an existing
column in place without a migration.

## Test

```bash
flutter test test/core/database
```
