import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables/adhkar_table.dart';
import 'tables/local_metadata_table.dart';
import 'tables/quran_ayahs_table.dart';
import 'tables/quran_surahs_table.dart';
import 'tables/routine_events_table.dart';

part 'app_database.g.dart';

/// A throwaway table used only to prove the local SQLite pipeline works.
///
/// Remove it once real Quran, bookmark, last-read, or adhkar tables exist.
class ThrowawayEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get value => text()();
}

/// The app's local-only SQLite database.
///
/// Constructing an instance does not touch the file system. Production code
/// should use [AppDatabase.lazy], which resolves and opens the documents-
/// directory file only on the first query.
@DriftDatabase(
  tables: [
    ThrowawayEntries,
    Adhkar,
    LocalMetadata,
    QuranSurahs,
    QuranAyahs,
    RoutineEvents,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// The app-wide production instance.
  ///
  /// Merely referencing it opens nothing; the file is opened on first query.
  static final AppDatabase instance = AppDatabase.lazy();

  /// Opens `<documents>/mujahid.sqlite` on first use.
  ///
  /// `path_provider` and the native SQLite library are both reached lazily
  /// through `LazyDatabase`.
  factory AppDatabase.lazy() {
    return AppDatabase(
      LazyDatabase(() async {
        final directory = await getApplicationDocumentsDirectory();
        final file = File(p.join(directory.path, 'mujahid.sqlite'));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  /// An in-memory database for tests.
  factory AppDatabase.inMemory() => AppDatabase(NativeDatabase.memory());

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
        // Quran content tables are added by the offline data foundation task.
        // They are created only when the installed database predates v3.
        await m.createTable(quranSurahs);
        await m.createTable(quranAyahs);
      }
      if (from < 4) {
        await m.createTable(routineEvents);
      }
    },
  );
}
