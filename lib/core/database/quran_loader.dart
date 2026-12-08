import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import 'app_database.dart';

/// Bundled offline Quran content location.
const String kQuranAssetPath = 'assets/data/quran_uthmani.json';

/// Metadata key holding the currently loaded Quran content version.
const String kQuranContentVersionKey = 'quran_content_version';

/// Bump when the bundled Quran JSON changes.
const int kQuranContentVersion = 1;

/// Expected dataset shape: 114 surahs and 6,236 ayahs (Uthmani Hafs).
const int kQuranExpectedSurahCount = 114;
const int kQuranExpectedAyahCount = 6236;

typedef QuranJsonReader = Future<String> Function();

/// One ayah of the bundled offline Quran dataset.
class _QuranVerse {
  const _QuranVerse({required this.number, required this.text});

  final int number;
  final String text;
}

/// One surah of the bundled offline Quran dataset.
class _QuranSurah {
  const _QuranSurah({
    required this.number,
    required this.name,
    required this.type,
    required this.notice,
    required this.verses,
  });

  final int number;
  final String name;
  final String type;
  final String? notice;
  final List<_QuranVerse> verses;
}

/// Loads the bundled offline Quran content into [AppDatabase] once per
/// content version.
///
/// The import replaces the previous Quran content inside one transaction, so
/// re-running it is safe, idempotent and never touches unrelated content such
/// as the Adhkar rows. A matching stored version is a no-op.
class QuranLoader {
  QuranLoader({required this.database, QuranJsonReader? readJson})
    : _readJson = readJson ?? (() => rootBundle.loadString(kQuranAssetPath));

  final AppDatabase database;
  final QuranJsonReader _readJson;

  /// Returns true when rows were reloaded, false when already current.
  Future<bool> loadIfNeeded({int contentVersion = kQuranContentVersion}) async {
    if (await _storedVersion() == contentVersion) return false;

    final surahs = _parse(await _readJson());
    await database.transaction(() async {
      await database.delete(database.quranAyahs).go();
      await database.delete(database.quranSurahs).go();
      final surahCompanions = <QuranSurahsCompanion>[];
      final ayahCompanions = <QuranAyahsCompanion>[];
      for (final surah in surahs) {
        surahCompanions.add(
          QuranSurahsCompanion.insert(
            number: Value(surah.number),
            name: surah.name,
            type: surah.type,
          ),
        );
        for (final verse in surah.verses) {
          ayahCompanions.add(
            QuranAyahsCompanion.insert(
              surahId: surah.number,
              number: verse.number,
              content: verse.text,
              sajda: Value(false),
            ),
          );
        }
      }
      await database.batch((batch) {
        batch.insertAll(database.quranSurahs, surahCompanions);
        batch.insertAll(database.quranAyahs, ayahCompanions);
      });
      await database
          .into(database.localMetadata)
          .insertOnConflictUpdate(
            LocalMetadataCompanion.insert(
              key: kQuranContentVersionKey,
              value: contentVersion.toString(),
            ),
          );
    });
    return true;
  }

  Future<int?> _storedVersion() async {
    final row =
        await (database.select(database.localMetadata)
              ..where((table) => table.key.equals(kQuranContentVersionKey)))
            .getSingleOrNull();
    return row == null ? null : int.tryParse(row.value);
  }

  List<_QuranSurah> _parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Quran asset must contain a list');
    }
    if (decoded.length != kQuranExpectedSurahCount) {
      throw FormatException(
        'Expected $kQuranExpectedSurahCount surahs, found ${decoded.length}',
      );
    }

    final surahs = <_QuranSurah>[
      for (final item in decoded)
        if (item is Map<String, dynamic>)
          _surahFromJson(item)
        else
          throw const FormatException('Each Quran entry must be an object'),
    ];

    final ayahCount = surahs.fold<int>(
      0,
      (total, surah) => total + surah.verses.length,
    );
    if (ayahCount != kQuranExpectedAyahCount) {
      throw FormatException(
        'Expected $kQuranExpectedAyahCount ayahs, found $ayahCount',
      );
    }
    return surahs;
  }

  _QuranSurah _surahFromJson(Map<String, dynamic> json) {
    final number = json['number'];
    final name = json['name'];
    final type = json['type'];
    final notice = json['notice'];
    final versesRaw = json['verses'];
    if (number is! int || name is! String || type is! String) {
      throw const FormatException('Malformed surah entry');
    }
    if (versesRaw is! List) {
      throw const FormatException('Malformed surah verses');
    }

    final verses = <_QuranVerse>[
      for (final verse in versesRaw)
        if (verse is Map<String, dynamic>)
          _verseFromJson(verse, number)
        else
          throw const FormatException('Each verse must be an object'),
    ];
    if (verses.isEmpty) {
      throw FormatException('Surah $number has no verses');
    }
    return _QuranSurah(
      number: number,
      name: name,
      type: type,
      notice: notice is String ? notice : null,
      verses: verses,
    );
  }

  _QuranVerse _verseFromJson(Map<String, dynamic> json, int surahNumber) {
    final id = json['id'];
    final text = json['text'];
    if (id is! int || text is! String || text.trim().isEmpty) {
      throw FormatException('Malformed ayah in surah $surahNumber');
    }
    return _QuranVerse(number: id, text: text);
  }
}
