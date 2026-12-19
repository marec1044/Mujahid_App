import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../domain/entities/hadith.dart';
import '../../domain/hadith_daily.dart';
import '../../domain/repositories/hadith_repository.dart';

/// An [HadithRepository] backed by a read‑only SQLite asset bundle.
///
/// The bundled file [hadith.sqlite] is expected at runtime under
/// `assets/data/hadith.sqlite`. At first launch the asset is copied from the
/// package flutter assets to the application documents directory (if not
/// already present) and subsequent starts reuse the copy.
class AssetHadithRepository implements HadithRepository {
  /// ByteData of the bundled SQLite asset.
  final ByteData _bundle;

  AssetHadithRepository({required ByteData bundle}) : _bundle = bundle;

  /// Ensures the SQLite file exists in the documents directory.
  Future<File> _ensureDbFile() async {
    final dir = await getApplicationDocumentsDirectory();
    // Version the destination so older installed copies (35k-hadith or the
    // earlier 150-hadith build) cannot survive after the curated bundle ships.
    final file = File('${dir.path}/hadith_v4.sqlite');
    if (!await file.exists()) {
      final out = File(file.path);
      await out.create(recursive: true);
      final bytes = _bundle.buffer.asUint8List(
        _bundle.offsetInBytes,
        _bundle.offsetInBytes + _bundle.lengthInBytes,
      );
      await out.writeAsBytes(bytes, flush: true);
    }
    return file;
  }

  /// Open a read‑only connection to the bundled database.
  Database _open() {
    final db = sqlite3.open(_dbFile!.path, mode: OpenMode.readOnly);
    db.execute('PRAGMA query_only = ON');
    return db;
  }

  Future<File> get dbFile async {
    _dbFile ??= await _ensureDbFile();
    return _dbFile!;
  }

  File? _dbFile;

  // ---- Helper: run a query and return a list of maps ----
  Future<List<Map<String, dynamic>>> _query(
    String sql, {
    List<dynamic>? args,
  }) async {
    await dbFile;
    final db = _open();
    try {
      final result = args != null ? db.select(sql, args) : db.select(sql);
      return result;
    } finally {
      db.close();
    }
  }

  // ── HadithRepository implementation ──────────────────────

  @override
  Future<List<Hadith>> getHadiths({int limit = 20, int offset = 0}) async {
    final sql = '''
      SELECT h.id, h.book_id, b.name AS book_name, h.number, h.text, h.grades
      FROM hadith h
      JOIN hadith_book b ON b.id = h.book_id
      ORDER BY book_id, number
      LIMIT ? OFFSET ?
    ''';
    final args = [limit, offset];
    final rows = await _query(sql, args: args);
    return rows.map((r) => _mapRow(r)).toList();
  }

  @override
  Future<Hadith?> getHadith(String id) async {
    final sql = '''
      SELECT h.id, h.book_id, b.name AS book_name, h.number, h.text, h.grades
      FROM hadith h
      JOIN hadith_book b ON b.id = h.book_id
      WHERE h.id = ?
    ''';
    final rows = await _query(sql, args: [id]);
    if (rows.isEmpty) return null;
    return _mapRow(rows.first);
  }

  @override
  Future<Hadith> getDailyHadith(DateTime date) async {
    final totalCount = await getCount();
    if (totalCount == 0) {
      throw StateError('No hadith found in the database');
    }
    final index = dailyIndexOf(date, totalCount);
    final hadiths = await getHadiths(limit: 1, offset: index);
    return hadiths.isNotEmpty
        ? hadiths.first
        : throw StateError('No hadith found at index $index');
  }

  @override
  Future<List<HadithBook>> getBooks() async {
    final sql = 'SELECT id, name FROM hadith_book';
    final rows = await _query(sql);
    return rows
        .map(
          (r) => HadithBook(id: r['id'] as String, name: r['name'] as String),
        )
        .toList();
  }

  @override
  Future<List<Hadith>> search(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    if (query.trim().isEmpty) {
      return getHadiths(limit: limit, offset: offset);
    }
    final normalizedQuery = _normalizeArabic(query);
    final terms = normalizedQuery
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toList(growable: false);
    if (terms.isEmpty) {
      return getHadiths(limit: limit, offset: offset);
    }
    // The curated bundle is intentionally small. Filtering the normalized
    // Arabic text in Dart makes search reliable for tashkeel, tatweel, and
    // common alef/yeh variants instead of depending on SQLite FTS token rules.
    final totalCount = await getCount();
    final all = await getHadiths(limit: totalCount);
    // Include the book name so queries like "البخاري" or "مسلم" work too.
    final searchable = [
      for (final hadith in all)
        _normalizeArabic('${hadith.book.name} ${hadith.text}'),
    ];
    var include = [
      for (var i = 0; i < all.length; i++)
        if (terms.every(searchable[i].contains)) i,
    ];
    if (include.isEmpty) {
      final relaxed = <String>[];
      for (final term in terms) {
        var effectiveTerm = term;
        if (term.startsWith('ال') &&
            term.length > 3 &&
            !searchable.any((text) => text.contains(term))) {
          // Users often type the definite article ("النية", "العلم") while
          // the narration may mention the noun without it.
          effectiveTerm = term.substring(2);
        }
        relaxed.add(effectiveTerm);
      }
      include = [
        for (var i = 0; i < all.length; i++)
          if (relaxed.every(searchable[i].contains)) i,
      ];
    }
    final matches = [for (final i in include) all[i]];
    if (matches.isNotEmpty) {
      return matches.skip(offset).take(limit).toList(growable: false);
    }

    final ftsQuery = _normalizeFtsQuery(normalizedQuery);
    final sql = '''
      SELECT h.id, h.book_id, b.name AS book_name, h.number, h.text, h.grades
      FROM hadith_fts f
      JOIN hadith h ON h.id = f.id
      JOIN hadith_book b ON b.id = h.book_id
      WHERE f MATCH ?
      LIMIT ? OFFSET ?
    ''';
    final args = [ftsQuery, limit, offset];
    try {
      final rows = await _query(sql, args: args);
      return rows.map((r) => _mapRow(r)).toList();
    } on SqliteException {
      // FTS syntax varies with punctuation and user-entered operators. A
      // plain LIKE fallback keeps search useful instead of surfacing SQL.
      final fallbackSql = '''
        SELECT h.id, h.book_id, b.name AS book_name, h.number, h.text, h.grades
        FROM hadith h
        JOIN hadith_book b ON b.id = h.book_id
        WHERE h.text LIKE ?
        ORDER BY h.book_id, h.number
        LIMIT ? OFFSET ?
      ''';
      final rows = await _query(
        fallbackSql,
        args: ['%${query.trim()}%', limit, offset],
      );
      return rows.map((r) => _mapRow(r)).toList();
    }
  }

  String _normalizeFtsQuery(String query) {
    final terms = query
        .replaceAll(RegExp(r'[^\p{L}\p{N}_]+', unicode: true), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .map((term) => '"${term.replaceAll('"', '""')}"')
        .toList();
    return terms.join(' AND ');
  }

  String _normalizeArabic(String value) {
    return value
        .replaceAll(
          RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]'),
          '',
        )
        .replaceAll('ـ', '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  @override
  Future<int> getCount() async {
    final sql = 'SELECT count(*) as cnt FROM hadith';
    final rows = await _query(sql);
    return int.tryParse(rows.first['cnt']?.toString() ?? '0') ?? 0;
  }

  Hadith _mapRow(Map<String, dynamic> r) {
    final gradesJson = r['grades'];
    List<HadithGrade>? grades;
    if (gradesJson != null && gradesJson is String) {
      final decoded = jsonDecode(gradesJson);
      grades = (decoded as List).map((g) {
        final name = g['name'] as String;
        final grade = g['grade'] as String;
        return HadithGrade(name: name, grade: grade);
      }).toList();
    }
    return Hadith(
      id: r['id'] as String,
      book: HadithBook(
        id: r['book_id'] as String,
        name: (r['book_name'] as String?) ?? '',
      ),
      number: (r['number'] as num).toInt(),
      text: r['text'] as String,
      grades: grades,
    );
  }
}
