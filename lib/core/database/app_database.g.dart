// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ThrowawayEntriesTable extends ThrowawayEntries
    with TableInfo<$ThrowawayEntriesTable, ThrowawayEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ThrowawayEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'throwaway_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ThrowawayEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ThrowawayEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ThrowawayEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $ThrowawayEntriesTable createAlias(String alias) {
    return $ThrowawayEntriesTable(attachedDatabase, alias);
  }
}

class ThrowawayEntry extends DataClass implements Insertable<ThrowawayEntry> {
  final int id;
  final String value;
  const ThrowawayEntry({required this.id, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['value'] = Variable<String>(value);
    return map;
  }

  ThrowawayEntriesCompanion toCompanion(bool nullToAbsent) {
    return ThrowawayEntriesCompanion(id: Value(id), value: Value(value));
  }

  factory ThrowawayEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ThrowawayEntry(
      id: serializer.fromJson<int>(json['id']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'value': serializer.toJson<String>(value),
    };
  }

  ThrowawayEntry copyWith({int? id, String? value}) =>
      ThrowawayEntry(id: id ?? this.id, value: value ?? this.value);
  ThrowawayEntry copyWithCompanion(ThrowawayEntriesCompanion data) {
    return ThrowawayEntry(
      id: data.id.present ? data.id.value : this.id,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ThrowawayEntry(')
          ..write('id: $id, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ThrowawayEntry &&
          other.id == this.id &&
          other.value == this.value);
}

class ThrowawayEntriesCompanion extends UpdateCompanion<ThrowawayEntry> {
  final Value<int> id;
  final Value<String> value;
  const ThrowawayEntriesCompanion({
    this.id = const Value.absent(),
    this.value = const Value.absent(),
  });
  ThrowawayEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String value,
  }) : value = Value(value);
  static Insertable<ThrowawayEntry> custom({
    Expression<int>? id,
    Expression<String>? value,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (value != null) 'value': value,
    });
  }

  ThrowawayEntriesCompanion copyWith({Value<int>? id, Value<String>? value}) {
    return ThrowawayEntriesCompanion(
      id: id ?? this.id,
      value: value ?? this.value,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ThrowawayEntriesCompanion(')
          ..write('id: $id, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }
}

class $AdhkarTable extends Adhkar with TableInfo<$AdhkarTable, AdhkarData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdhkarTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repeatCountMeta = const VerificationMeta(
    'repeatCount',
  );
  @override
  late final GeneratedColumn<int> repeatCount = GeneratedColumn<int>(
    'repeatCount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _virtueMeta = const VerificationMeta('virtue');
  @override
  late final GeneratedColumn<String> virtue = GeneratedColumn<String>(
    'virtue',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    content,
    repeatCount,
    source,
    virtue,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'adhkar';
  @override
  VerificationContext validateIntegrity(
    Insertable<AdhkarData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('repeatCount')) {
      context.handle(
        _repeatCountMeta,
        repeatCount.isAcceptableOrUnknown(
          data['repeatCount']!,
          _repeatCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_repeatCountMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('virtue')) {
      context.handle(
        _virtueMeta,
        virtue.isAcceptableOrUnknown(data['virtue']!, _virtueMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AdhkarData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AdhkarData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      repeatCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repeatCount'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      virtue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}virtue'],
      ),
    );
  }

  @override
  $AdhkarTable createAlias(String alias) {
    return $AdhkarTable(attachedDatabase, alias);
  }
}

class AdhkarData extends DataClass implements Insertable<AdhkarData> {
  final String id;
  final String category;
  final String content;
  final int repeatCount;
  final String source;
  final String? virtue;
  const AdhkarData({
    required this.id,
    required this.category,
    required this.content,
    required this.repeatCount,
    required this.source,
    this.virtue,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['text'] = Variable<String>(content);
    map['repeatCount'] = Variable<int>(repeatCount);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || virtue != null) {
      map['virtue'] = Variable<String>(virtue);
    }
    return map;
  }

  AdhkarCompanion toCompanion(bool nullToAbsent) {
    return AdhkarCompanion(
      id: Value(id),
      category: Value(category),
      content: Value(content),
      repeatCount: Value(repeatCount),
      source: Value(source),
      virtue: virtue == null && nullToAbsent
          ? const Value.absent()
          : Value(virtue),
    );
  }

  factory AdhkarData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AdhkarData(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      content: serializer.fromJson<String>(json['content']),
      repeatCount: serializer.fromJson<int>(json['repeatCount']),
      source: serializer.fromJson<String>(json['source']),
      virtue: serializer.fromJson<String?>(json['virtue']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'content': serializer.toJson<String>(content),
      'repeatCount': serializer.toJson<int>(repeatCount),
      'source': serializer.toJson<String>(source),
      'virtue': serializer.toJson<String?>(virtue),
    };
  }

  AdhkarData copyWith({
    String? id,
    String? category,
    String? content,
    int? repeatCount,
    String? source,
    Value<String?> virtue = const Value.absent(),
  }) => AdhkarData(
    id: id ?? this.id,
    category: category ?? this.category,
    content: content ?? this.content,
    repeatCount: repeatCount ?? this.repeatCount,
    source: source ?? this.source,
    virtue: virtue.present ? virtue.value : this.virtue,
  );
  AdhkarData copyWithCompanion(AdhkarCompanion data) {
    return AdhkarData(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      content: data.content.present ? data.content.value : this.content,
      repeatCount: data.repeatCount.present
          ? data.repeatCount.value
          : this.repeatCount,
      source: data.source.present ? data.source.value : this.source,
      virtue: data.virtue.present ? data.virtue.value : this.virtue,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarData(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('content: $content, ')
          ..write('repeatCount: $repeatCount, ')
          ..write('source: $source, ')
          ..write('virtue: $virtue')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, category, content, repeatCount, source, virtue);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AdhkarData &&
          other.id == this.id &&
          other.category == this.category &&
          other.content == this.content &&
          other.repeatCount == this.repeatCount &&
          other.source == this.source &&
          other.virtue == this.virtue);
}

class AdhkarCompanion extends UpdateCompanion<AdhkarData> {
  final Value<String> id;
  final Value<String> category;
  final Value<String> content;
  final Value<int> repeatCount;
  final Value<String> source;
  final Value<String?> virtue;
  final Value<int> rowid;
  const AdhkarCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.content = const Value.absent(),
    this.repeatCount = const Value.absent(),
    this.source = const Value.absent(),
    this.virtue = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AdhkarCompanion.insert({
    required String id,
    required String category,
    required String content,
    required int repeatCount,
    required String source,
    this.virtue = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       content = Value(content),
       repeatCount = Value(repeatCount),
       source = Value(source);
  static Insertable<AdhkarData> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? content,
    Expression<int>? repeatCount,
    Expression<String>? source,
    Expression<String>? virtue,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (content != null) 'text': content,
      if (repeatCount != null) 'repeatCount': repeatCount,
      if (source != null) 'source': source,
      if (virtue != null) 'virtue': virtue,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AdhkarCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<String>? content,
    Value<int>? repeatCount,
    Value<String>? source,
    Value<String?>? virtue,
    Value<int>? rowid,
  }) {
    return AdhkarCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      content: content ?? this.content,
      repeatCount: repeatCount ?? this.repeatCount,
      source: source ?? this.source,
      virtue: virtue ?? this.virtue,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (repeatCount.present) {
      map['repeatCount'] = Variable<int>(repeatCount.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (virtue.present) {
      map['virtue'] = Variable<String>(virtue.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('content: $content, ')
          ..write('repeatCount: $repeatCount, ')
          ..write('source: $source, ')
          ..write('virtue: $virtue, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalMetadataTable extends LocalMetadata
    with TableInfo<$LocalMetadataTable, LocalMetadataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMetadataData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  LocalMetadataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMetadataData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $LocalMetadataTable createAlias(String alias) {
    return $LocalMetadataTable(attachedDatabase, alias);
  }
}

class LocalMetadataData extends DataClass
    implements Insertable<LocalMetadataData> {
  final String key;
  final String value;
  const LocalMetadataData({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  LocalMetadataCompanion toCompanion(bool nullToAbsent) {
    return LocalMetadataCompanion(key: Value(key), value: Value(value));
  }

  factory LocalMetadataData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMetadataData(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  LocalMetadataData copyWith({String? key, String? value}) =>
      LocalMetadataData(key: key ?? this.key, value: value ?? this.value);
  LocalMetadataData copyWithCompanion(LocalMetadataCompanion data) {
    return LocalMetadataData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMetadataData(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMetadataData &&
          other.key == this.key &&
          other.value == this.value);
}

class LocalMetadataCompanion extends UpdateCompanion<LocalMetadataData> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const LocalMetadataCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalMetadataCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<LocalMetadataData> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalMetadataCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return LocalMetadataCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalMetadataCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ThrowawayEntriesTable throwawayEntries = $ThrowawayEntriesTable(
    this,
  );
  late final $AdhkarTable adhkar = $AdhkarTable(this);
  late final $LocalMetadataTable localMetadata = $LocalMetadataTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    throwawayEntries,
    adhkar,
    localMetadata,
  ];
}

typedef $$ThrowawayEntriesTableCreateCompanionBuilder =
    ThrowawayEntriesCompanion Function({Value<int> id, required String value});
typedef $$ThrowawayEntriesTableUpdateCompanionBuilder =
    ThrowawayEntriesCompanion Function({Value<int> id, Value<String> value});

class $$ThrowawayEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $ThrowawayEntriesTable> {
  $$ThrowawayEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ThrowawayEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $ThrowawayEntriesTable> {
  $$ThrowawayEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ThrowawayEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ThrowawayEntriesTable> {
  $$ThrowawayEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$ThrowawayEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ThrowawayEntriesTable,
          ThrowawayEntry,
          $$ThrowawayEntriesTableFilterComposer,
          $$ThrowawayEntriesTableOrderingComposer,
          $$ThrowawayEntriesTableAnnotationComposer,
          $$ThrowawayEntriesTableCreateCompanionBuilder,
          $$ThrowawayEntriesTableUpdateCompanionBuilder,
          (
            ThrowawayEntry,
            BaseReferences<
              _$AppDatabase,
              $ThrowawayEntriesTable,
              ThrowawayEntry
            >,
          ),
          ThrowawayEntry,
          PrefetchHooks Function()
        > {
  $$ThrowawayEntriesTableTableManager(
    _$AppDatabase db,
    $ThrowawayEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ThrowawayEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ThrowawayEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ThrowawayEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> value = const Value.absent(),
              }) => ThrowawayEntriesCompanion(id: id, value: value),
          createCompanionCallback:
              ({Value<int> id = const Value.absent(), required String value}) =>
                  ThrowawayEntriesCompanion.insert(id: id, value: value),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ThrowawayEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ThrowawayEntriesTable,
      ThrowawayEntry,
      $$ThrowawayEntriesTableFilterComposer,
      $$ThrowawayEntriesTableOrderingComposer,
      $$ThrowawayEntriesTableAnnotationComposer,
      $$ThrowawayEntriesTableCreateCompanionBuilder,
      $$ThrowawayEntriesTableUpdateCompanionBuilder,
      (
        ThrowawayEntry,
        BaseReferences<_$AppDatabase, $ThrowawayEntriesTable, ThrowawayEntry>,
      ),
      ThrowawayEntry,
      PrefetchHooks Function()
    >;
typedef $$AdhkarTableCreateCompanionBuilder =
    AdhkarCompanion Function({
      required String id,
      required String category,
      required String content,
      required int repeatCount,
      required String source,
      Value<String?> virtue,
      Value<int> rowid,
    });
typedef $$AdhkarTableUpdateCompanionBuilder =
    AdhkarCompanion Function({
      Value<String> id,
      Value<String> category,
      Value<String> content,
      Value<int> repeatCount,
      Value<String> source,
      Value<String?> virtue,
      Value<int> rowid,
    });

class $$AdhkarTableFilterComposer
    extends Composer<_$AppDatabase, $AdhkarTable> {
  $$AdhkarTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repeatCount => $composableBuilder(
    column: $table.repeatCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get virtue => $composableBuilder(
    column: $table.virtue,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AdhkarTableOrderingComposer
    extends Composer<_$AppDatabase, $AdhkarTable> {
  $$AdhkarTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repeatCount => $composableBuilder(
    column: $table.repeatCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get virtue => $composableBuilder(
    column: $table.virtue,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AdhkarTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdhkarTable> {
  $$AdhkarTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get repeatCount => $composableBuilder(
    column: $table.repeatCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get virtue =>
      $composableBuilder(column: $table.virtue, builder: (column) => column);
}

class $$AdhkarTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdhkarTable,
          AdhkarData,
          $$AdhkarTableFilterComposer,
          $$AdhkarTableOrderingComposer,
          $$AdhkarTableAnnotationComposer,
          $$AdhkarTableCreateCompanionBuilder,
          $$AdhkarTableUpdateCompanionBuilder,
          (AdhkarData, BaseReferences<_$AppDatabase, $AdhkarTable, AdhkarData>),
          AdhkarData,
          PrefetchHooks Function()
        > {
  $$AdhkarTableTableManager(_$AppDatabase db, $AdhkarTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdhkarTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdhkarTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AdhkarTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> repeatCount = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> virtue = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AdhkarCompanion(
                id: id,
                category: category,
                content: content,
                repeatCount: repeatCount,
                source: source,
                virtue: virtue,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                required String content,
                required int repeatCount,
                required String source,
                Value<String?> virtue = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AdhkarCompanion.insert(
                id: id,
                category: category,
                content: content,
                repeatCount: repeatCount,
                source: source,
                virtue: virtue,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AdhkarTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdhkarTable,
      AdhkarData,
      $$AdhkarTableFilterComposer,
      $$AdhkarTableOrderingComposer,
      $$AdhkarTableAnnotationComposer,
      $$AdhkarTableCreateCompanionBuilder,
      $$AdhkarTableUpdateCompanionBuilder,
      (AdhkarData, BaseReferences<_$AppDatabase, $AdhkarTable, AdhkarData>),
      AdhkarData,
      PrefetchHooks Function()
    >;
typedef $$LocalMetadataTableCreateCompanionBuilder =
    LocalMetadataCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$LocalMetadataTableUpdateCompanionBuilder =
    LocalMetadataCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$LocalMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $LocalMetadataTable> {
  $$LocalMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalMetadataTable> {
  $$LocalMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalMetadataTable> {
  $$LocalMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$LocalMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalMetadataTable,
          LocalMetadataData,
          $$LocalMetadataTableFilterComposer,
          $$LocalMetadataTableOrderingComposer,
          $$LocalMetadataTableAnnotationComposer,
          $$LocalMetadataTableCreateCompanionBuilder,
          $$LocalMetadataTableUpdateCompanionBuilder,
          (
            LocalMetadataData,
            BaseReferences<
              _$AppDatabase,
              $LocalMetadataTable,
              LocalMetadataData
            >,
          ),
          LocalMetadataData,
          PrefetchHooks Function()
        > {
  $$LocalMetadataTableTableManager(_$AppDatabase db, $LocalMetadataTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) =>
                  LocalMetadataCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => LocalMetadataCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalMetadataTable,
      LocalMetadataData,
      $$LocalMetadataTableFilterComposer,
      $$LocalMetadataTableOrderingComposer,
      $$LocalMetadataTableAnnotationComposer,
      $$LocalMetadataTableCreateCompanionBuilder,
      $$LocalMetadataTableUpdateCompanionBuilder,
      (
        LocalMetadataData,
        BaseReferences<_$AppDatabase, $LocalMetadataTable, LocalMetadataData>,
      ),
      LocalMetadataData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ThrowawayEntriesTableTableManager get throwawayEntries =>
      $$ThrowawayEntriesTableTableManager(_db, _db.throwawayEntries);
  $$AdhkarTableTableManager get adhkar =>
      $$AdhkarTableTableManager(_db, _db.adhkar);
  $$LocalMetadataTableTableManager get localMetadata =>
      $$LocalMetadataTableTableManager(_db, _db.localMetadata);
}
