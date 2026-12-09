import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import 'app_database.dart';

/// Bundled Adhkar content location.
const String kAdhkarAssetPath = 'assets/data/adhkar.json';

/// Metadata key holding the currently loaded content version.
const String kAdhkarContentVersionKey = 'adhkar_content_version';

/// Bump when the bundled JSON changes.
const int kAdhkarContentVersion = 2;

typedef AdhkarJsonReader = Future<String> Function();

/// Loads the bundled Adhkar JSON into [AppDatabase] once per content version.
///
/// The load replaces all existing rows in one transaction, so re-running it is
/// safe and never duplicates content. A matching stored version is a no-op.
class AdhkarLoader {
  AdhkarLoader({required this.database, AdhkarJsonReader? readJson})
    : _readJson = readJson ?? (() => rootBundle.loadString(kAdhkarAssetPath));

  final AppDatabase database;
  final AdhkarJsonReader _readJson;

  /// Returns true when rows were reloaded, false when already current.
  Future<bool> loadIfNeeded({
    int contentVersion = kAdhkarContentVersion,
  }) async {
    if (await _storedVersion() == contentVersion) return false;

    final entries = _parse(await _readJson());
    await database.transaction(() async {
      await database.delete(database.adhkar).go();
      await database.batch((batch) {
        batch.insertAll(database.adhkar, entries);
      });
      await database
          .into(database.localMetadata)
          .insertOnConflictUpdate(
            LocalMetadataCompanion.insert(
              key: kAdhkarContentVersionKey,
              value: contentVersion.toString(),
            ),
          );
    });
    return true;
  }

  Future<int?> _storedVersion() async {
    final row =
        await (database.select(database.localMetadata)
              ..where((table) => table.key.equals(kAdhkarContentVersionKey)))
            .getSingleOrNull();
    return row == null ? null : int.tryParse(row.value);
  }

  List<AdhkarCompanion> _parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('adhkar.json must contain a list');
    }

    return [
      for (final item in decoded)
        if (item is Map<String, dynamic>)
          AdhkarCompanion.insert(
            id: _requiredString(item, 'id'),
            category: _requiredString(item, 'category'),
            content: _requiredString(item, 'text'),
            repeatCount: _requiredInt(item, 'repeatCount'),
            source: _requiredString(item, 'source'),
            virtue: _optionalString(item, 'virtue'),
          )
        else
          throw const FormatException('Each Adhkar entry must be an object'),
    ];
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('Expected "$key" to be a string');
  }

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) return value;
    throw FormatException('Expected "$key" to be an integer');
  }

  static Value<String?> _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return const Value(null);
    if (value is String) return Value(value);
    throw FormatException('Expected "$key" to be a string or null');
  }
}
