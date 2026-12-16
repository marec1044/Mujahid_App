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

class $QuranSurahsTable extends QuranSurahs
    with TableInfo<$QuranSurahsTable, QuranSurah> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuranSurahsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<int> number = GeneratedColumn<int>(
    'number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [number, name, type];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quran_surahs';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuranSurah> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {number};
  @override
  QuranSurah map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuranSurah(
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}number'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
    );
  }

  @override
  $QuranSurahsTable createAlias(String alias) {
    return $QuranSurahsTable(attachedDatabase, alias);
  }
}

class QuranSurah extends DataClass implements Insertable<QuranSurah> {
  final int number;
  final String name;
  final String type;
  const QuranSurah({
    required this.number,
    required this.name,
    required this.type,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['number'] = Variable<int>(number);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    return map;
  }

  QuranSurahsCompanion toCompanion(bool nullToAbsent) {
    return QuranSurahsCompanion(
      number: Value(number),
      name: Value(name),
      type: Value(type),
    );
  }

  factory QuranSurah.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuranSurah(
      number: serializer.fromJson<int>(json['number']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'number': serializer.toJson<int>(number),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
    };
  }

  QuranSurah copyWith({int? number, String? name, String? type}) => QuranSurah(
    number: number ?? this.number,
    name: name ?? this.name,
    type: type ?? this.type,
  );
  QuranSurah copyWithCompanion(QuranSurahsCompanion data) {
    return QuranSurah(
      number: data.number.present ? data.number.value : this.number,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuranSurah(')
          ..write('number: $number, ')
          ..write('name: $name, ')
          ..write('type: $type')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(number, name, type);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuranSurah &&
          other.number == this.number &&
          other.name == this.name &&
          other.type == this.type);
}

class QuranSurahsCompanion extends UpdateCompanion<QuranSurah> {
  final Value<int> number;
  final Value<String> name;
  final Value<String> type;
  const QuranSurahsCompanion({
    this.number = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
  });
  QuranSurahsCompanion.insert({
    this.number = const Value.absent(),
    required String name,
    required String type,
  }) : name = Value(name),
       type = Value(type);
  static Insertable<QuranSurah> custom({
    Expression<int>? number,
    Expression<String>? name,
    Expression<String>? type,
  }) {
    return RawValuesInsertable({
      if (number != null) 'number': number,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
    });
  }

  QuranSurahsCompanion copyWith({
    Value<int>? number,
    Value<String>? name,
    Value<String>? type,
  }) {
    return QuranSurahsCompanion(
      number: number ?? this.number,
      name: name ?? this.name,
      type: type ?? this.type,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (number.present) {
      map['number'] = Variable<int>(number.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuranSurahsCompanion(')
          ..write('number: $number, ')
          ..write('name: $name, ')
          ..write('type: $type')
          ..write(')'))
        .toString();
  }
}

class $QuranAyahsTable extends QuranAyahs
    with TableInfo<$QuranAyahsTable, QuranAyah> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuranAyahsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _surahIdMeta = const VerificationMeta(
    'surahId',
  );
  @override
  late final GeneratedColumn<int> surahId = GeneratedColumn<int>(
    'surah_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<int> number = GeneratedColumn<int>(
    'number',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _pageMeta = const VerificationMeta('page');
  @override
  late final GeneratedColumn<int> page = GeneratedColumn<int>(
    'page',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _juzMeta = const VerificationMeta('juz');
  @override
  late final GeneratedColumn<int> juz = GeneratedColumn<int>(
    'juz',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rubIdMeta = const VerificationMeta('rubId');
  @override
  late final GeneratedColumn<int> rubId = GeneratedColumn<int>(
    'rub_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sajdaMeta = const VerificationMeta('sajda');
  @override
  late final GeneratedColumn<bool> sajda = GeneratedColumn<bool>(
    'sajda',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("sajda" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    surahId,
    number,
    content,
    page,
    juz,
    rubId,
    sajda,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quran_ayahs';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuranAyah> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('surah_id')) {
      context.handle(
        _surahIdMeta,
        surahId.isAcceptableOrUnknown(data['surah_id']!, _surahIdMeta),
      );
    } else if (isInserting) {
      context.missing(_surahIdMeta);
    }
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    } else if (isInserting) {
      context.missing(_numberMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('page')) {
      context.handle(
        _pageMeta,
        page.isAcceptableOrUnknown(data['page']!, _pageMeta),
      );
    }
    if (data.containsKey('juz')) {
      context.handle(
        _juzMeta,
        juz.isAcceptableOrUnknown(data['juz']!, _juzMeta),
      );
    }
    if (data.containsKey('rub_id')) {
      context.handle(
        _rubIdMeta,
        rubId.isAcceptableOrUnknown(data['rub_id']!, _rubIdMeta),
      );
    }
    if (data.containsKey('sajda')) {
      context.handle(
        _sajdaMeta,
        sajda.isAcceptableOrUnknown(data['sajda']!, _sajdaMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {surahId, number};
  @override
  QuranAyah map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuranAyah(
      surahId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_id'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}number'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      page: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page'],
      ),
      juz: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}juz'],
      ),
      rubId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rub_id'],
      ),
      sajda: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}sajda'],
      )!,
    );
  }

  @override
  $QuranAyahsTable createAlias(String alias) {
    return $QuranAyahsTable(attachedDatabase, alias);
  }
}

class QuranAyah extends DataClass implements Insertable<QuranAyah> {
  final int surahId;
  final int number;
  final String content;
  final int? page;
  final int? juz;
  final int? rubId;
  final bool sajda;
  const QuranAyah({
    required this.surahId,
    required this.number,
    required this.content,
    this.page,
    this.juz,
    this.rubId,
    required this.sajda,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['surah_id'] = Variable<int>(surahId);
    map['number'] = Variable<int>(number);
    map['text'] = Variable<String>(content);
    if (!nullToAbsent || page != null) {
      map['page'] = Variable<int>(page);
    }
    if (!nullToAbsent || juz != null) {
      map['juz'] = Variable<int>(juz);
    }
    if (!nullToAbsent || rubId != null) {
      map['rub_id'] = Variable<int>(rubId);
    }
    map['sajda'] = Variable<bool>(sajda);
    return map;
  }

  QuranAyahsCompanion toCompanion(bool nullToAbsent) {
    return QuranAyahsCompanion(
      surahId: Value(surahId),
      number: Value(number),
      content: Value(content),
      page: page == null && nullToAbsent ? const Value.absent() : Value(page),
      juz: juz == null && nullToAbsent ? const Value.absent() : Value(juz),
      rubId: rubId == null && nullToAbsent
          ? const Value.absent()
          : Value(rubId),
      sajda: Value(sajda),
    );
  }

  factory QuranAyah.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuranAyah(
      surahId: serializer.fromJson<int>(json['surahId']),
      number: serializer.fromJson<int>(json['number']),
      content: serializer.fromJson<String>(json['content']),
      page: serializer.fromJson<int?>(json['page']),
      juz: serializer.fromJson<int?>(json['juz']),
      rubId: serializer.fromJson<int?>(json['rubId']),
      sajda: serializer.fromJson<bool>(json['sajda']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'surahId': serializer.toJson<int>(surahId),
      'number': serializer.toJson<int>(number),
      'content': serializer.toJson<String>(content),
      'page': serializer.toJson<int?>(page),
      'juz': serializer.toJson<int?>(juz),
      'rubId': serializer.toJson<int?>(rubId),
      'sajda': serializer.toJson<bool>(sajda),
    };
  }

  QuranAyah copyWith({
    int? surahId,
    int? number,
    String? content,
    Value<int?> page = const Value.absent(),
    Value<int?> juz = const Value.absent(),
    Value<int?> rubId = const Value.absent(),
    bool? sajda,
  }) => QuranAyah(
    surahId: surahId ?? this.surahId,
    number: number ?? this.number,
    content: content ?? this.content,
    page: page.present ? page.value : this.page,
    juz: juz.present ? juz.value : this.juz,
    rubId: rubId.present ? rubId.value : this.rubId,
    sajda: sajda ?? this.sajda,
  );
  QuranAyah copyWithCompanion(QuranAyahsCompanion data) {
    return QuranAyah(
      surahId: data.surahId.present ? data.surahId.value : this.surahId,
      number: data.number.present ? data.number.value : this.number,
      content: data.content.present ? data.content.value : this.content,
      page: data.page.present ? data.page.value : this.page,
      juz: data.juz.present ? data.juz.value : this.juz,
      rubId: data.rubId.present ? data.rubId.value : this.rubId,
      sajda: data.sajda.present ? data.sajda.value : this.sajda,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuranAyah(')
          ..write('surahId: $surahId, ')
          ..write('number: $number, ')
          ..write('content: $content, ')
          ..write('page: $page, ')
          ..write('juz: $juz, ')
          ..write('rubId: $rubId, ')
          ..write('sajda: $sajda')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(surahId, number, content, page, juz, rubId, sajda);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuranAyah &&
          other.surahId == this.surahId &&
          other.number == this.number &&
          other.content == this.content &&
          other.page == this.page &&
          other.juz == this.juz &&
          other.rubId == this.rubId &&
          other.sajda == this.sajda);
}

class QuranAyahsCompanion extends UpdateCompanion<QuranAyah> {
  final Value<int> surahId;
  final Value<int> number;
  final Value<String> content;
  final Value<int?> page;
  final Value<int?> juz;
  final Value<int?> rubId;
  final Value<bool> sajda;
  final Value<int> rowid;
  const QuranAyahsCompanion({
    this.surahId = const Value.absent(),
    this.number = const Value.absent(),
    this.content = const Value.absent(),
    this.page = const Value.absent(),
    this.juz = const Value.absent(),
    this.rubId = const Value.absent(),
    this.sajda = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuranAyahsCompanion.insert({
    required int surahId,
    required int number,
    required String content,
    this.page = const Value.absent(),
    this.juz = const Value.absent(),
    this.rubId = const Value.absent(),
    this.sajda = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : surahId = Value(surahId),
       number = Value(number),
       content = Value(content);
  static Insertable<QuranAyah> custom({
    Expression<int>? surahId,
    Expression<int>? number,
    Expression<String>? content,
    Expression<int>? page,
    Expression<int>? juz,
    Expression<int>? rubId,
    Expression<bool>? sajda,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (surahId != null) 'surah_id': surahId,
      if (number != null) 'number': number,
      if (content != null) 'text': content,
      if (page != null) 'page': page,
      if (juz != null) 'juz': juz,
      if (rubId != null) 'rub_id': rubId,
      if (sajda != null) 'sajda': sajda,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuranAyahsCompanion copyWith({
    Value<int>? surahId,
    Value<int>? number,
    Value<String>? content,
    Value<int?>? page,
    Value<int?>? juz,
    Value<int?>? rubId,
    Value<bool>? sajda,
    Value<int>? rowid,
  }) {
    return QuranAyahsCompanion(
      surahId: surahId ?? this.surahId,
      number: number ?? this.number,
      content: content ?? this.content,
      page: page ?? this.page,
      juz: juz ?? this.juz,
      rubId: rubId ?? this.rubId,
      sajda: sajda ?? this.sajda,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (surahId.present) {
      map['surah_id'] = Variable<int>(surahId.value);
    }
    if (number.present) {
      map['number'] = Variable<int>(number.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (page.present) {
      map['page'] = Variable<int>(page.value);
    }
    if (juz.present) {
      map['juz'] = Variable<int>(juz.value);
    }
    if (rubId.present) {
      map['rub_id'] = Variable<int>(rubId.value);
    }
    if (sajda.present) {
      map['sajda'] = Variable<bool>(sajda.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuranAyahsCompanion(')
          ..write('surahId: $surahId, ')
          ..write('number: $number, ')
          ..write('content: $content, ')
          ..write('page: $page, ')
          ..write('juz: $juz, ')
          ..write('rubId: $rubId, ')
          ..write('sajda: $sajda, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutineEventsTable extends RoutineEvents
    with TableInfo<$RoutineEventsTable, RoutineEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activityTypeMeta = const VerificationMeta(
    'activityType',
  );
  @override
  late final GeneratedColumn<String> activityType = GeneratedColumn<String>(
    'activityType',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activityKeyMeta = const VerificationMeta(
    'activityKey',
  );
  @override
  late final GeneratedColumn<String> activityKey = GeneratedColumn<String>(
    'activityKey',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurredAt',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'durationSeconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    activityType,
    activityKey,
    occurredAt,
    durationSeconds,
    count,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('activityType')) {
      context.handle(
        _activityTypeMeta,
        activityType.isAcceptableOrUnknown(
          data['activityType']!,
          _activityTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activityTypeMeta);
    }
    if (data.containsKey('activityKey')) {
      context.handle(
        _activityKeyMeta,
        activityKey.isAcceptableOrUnknown(
          data['activityKey']!,
          _activityKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activityKeyMeta);
    }
    if (data.containsKey('occurredAt')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurredAt']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('durationSeconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['durationSeconds']!,
          _durationSecondsMeta,
        ),
      );
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      activityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}activityType'],
      )!,
      activityKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}activityKey'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurredAt'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}durationSeconds'],
      ),
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      ),
    );
  }

  @override
  $RoutineEventsTable createAlias(String alias) {
    return $RoutineEventsTable(attachedDatabase, alias);
  }
}

class RoutineEvent extends DataClass implements Insertable<RoutineEvent> {
  final String id;
  final String activityType;
  final String activityKey;
  final DateTime occurredAt;
  final int? durationSeconds;
  final int? count;
  const RoutineEvent({
    required this.id,
    required this.activityType,
    required this.activityKey,
    required this.occurredAt,
    this.durationSeconds,
    this.count,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['activityType'] = Variable<String>(activityType);
    map['activityKey'] = Variable<String>(activityKey);
    map['occurredAt'] = Variable<DateTime>(occurredAt);
    if (!nullToAbsent || durationSeconds != null) {
      map['durationSeconds'] = Variable<int>(durationSeconds);
    }
    if (!nullToAbsent || count != null) {
      map['count'] = Variable<int>(count);
    }
    return map;
  }

  RoutineEventsCompanion toCompanion(bool nullToAbsent) {
    return RoutineEventsCompanion(
      id: Value(id),
      activityType: Value(activityType),
      activityKey: Value(activityKey),
      occurredAt: Value(occurredAt),
      durationSeconds: durationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(durationSeconds),
      count: count == null && nullToAbsent
          ? const Value.absent()
          : Value(count),
    );
  }

  factory RoutineEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineEvent(
      id: serializer.fromJson<String>(json['id']),
      activityType: serializer.fromJson<String>(json['activityType']),
      activityKey: serializer.fromJson<String>(json['activityKey']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      durationSeconds: serializer.fromJson<int?>(json['durationSeconds']),
      count: serializer.fromJson<int?>(json['count']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'activityType': serializer.toJson<String>(activityType),
      'activityKey': serializer.toJson<String>(activityKey),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'durationSeconds': serializer.toJson<int?>(durationSeconds),
      'count': serializer.toJson<int?>(count),
    };
  }

  RoutineEvent copyWith({
    String? id,
    String? activityType,
    String? activityKey,
    DateTime? occurredAt,
    Value<int?> durationSeconds = const Value.absent(),
    Value<int?> count = const Value.absent(),
  }) => RoutineEvent(
    id: id ?? this.id,
    activityType: activityType ?? this.activityType,
    activityKey: activityKey ?? this.activityKey,
    occurredAt: occurredAt ?? this.occurredAt,
    durationSeconds: durationSeconds.present
        ? durationSeconds.value
        : this.durationSeconds,
    count: count.present ? count.value : this.count,
  );
  RoutineEvent copyWithCompanion(RoutineEventsCompanion data) {
    return RoutineEvent(
      id: data.id.present ? data.id.value : this.id,
      activityType: data.activityType.present
          ? data.activityType.value
          : this.activityType,
      activityKey: data.activityKey.present
          ? data.activityKey.value
          : this.activityKey,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      count: data.count.present ? data.count.value : this.count,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineEvent(')
          ..write('id: $id, ')
          ..write('activityType: $activityType, ')
          ..write('activityKey: $activityKey, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('count: $count')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    activityType,
    activityKey,
    occurredAt,
    durationSeconds,
    count,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineEvent &&
          other.id == this.id &&
          other.activityType == this.activityType &&
          other.activityKey == this.activityKey &&
          other.occurredAt == this.occurredAt &&
          other.durationSeconds == this.durationSeconds &&
          other.count == this.count);
}

class RoutineEventsCompanion extends UpdateCompanion<RoutineEvent> {
  final Value<String> id;
  final Value<String> activityType;
  final Value<String> activityKey;
  final Value<DateTime> occurredAt;
  final Value<int?> durationSeconds;
  final Value<int?> count;
  final Value<int> rowid;
  const RoutineEventsCompanion({
    this.id = const Value.absent(),
    this.activityType = const Value.absent(),
    this.activityKey = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.count = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutineEventsCompanion.insert({
    required String id,
    required String activityType,
    required String activityKey,
    required DateTime occurredAt,
    this.durationSeconds = const Value.absent(),
    this.count = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       activityType = Value(activityType),
       activityKey = Value(activityKey),
       occurredAt = Value(occurredAt);
  static Insertable<RoutineEvent> custom({
    Expression<String>? id,
    Expression<String>? activityType,
    Expression<String>? activityKey,
    Expression<DateTime>? occurredAt,
    Expression<int>? durationSeconds,
    Expression<int>? count,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (activityType != null) 'activityType': activityType,
      if (activityKey != null) 'activityKey': activityKey,
      if (occurredAt != null) 'occurredAt': occurredAt,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (count != null) 'count': count,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutineEventsCompanion copyWith({
    Value<String>? id,
    Value<String>? activityType,
    Value<String>? activityKey,
    Value<DateTime>? occurredAt,
    Value<int?>? durationSeconds,
    Value<int?>? count,
    Value<int>? rowid,
  }) {
    return RoutineEventsCompanion(
      id: id ?? this.id,
      activityType: activityType ?? this.activityType,
      activityKey: activityKey ?? this.activityKey,
      occurredAt: occurredAt ?? this.occurredAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      count: count ?? this.count,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (activityType.present) {
      map['activityType'] = Variable<String>(activityType.value);
    }
    if (activityKey.present) {
      map['activityKey'] = Variable<String>(activityKey.value);
    }
    if (occurredAt.present) {
      map['occurredAt'] = Variable<DateTime>(occurredAt.value);
    }
    if (durationSeconds.present) {
      map['durationSeconds'] = Variable<int>(durationSeconds.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineEventsCompanion(')
          ..write('id: $id, ')
          ..write('activityType: $activityType, ')
          ..write('activityKey: $activityKey, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('count: $count, ')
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
  late final $QuranSurahsTable quranSurahs = $QuranSurahsTable(this);
  late final $QuranAyahsTable quranAyahs = $QuranAyahsTable(this);
  late final $RoutineEventsTable routineEvents = $RoutineEventsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    throwawayEntries,
    adhkar,
    localMetadata,
    quranSurahs,
    quranAyahs,
    routineEvents,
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
typedef $$QuranSurahsTableCreateCompanionBuilder =
    QuranSurahsCompanion Function({
      Value<int> number,
      required String name,
      required String type,
    });
typedef $$QuranSurahsTableUpdateCompanionBuilder =
    QuranSurahsCompanion Function({
      Value<int> number,
      Value<String> name,
      Value<String> type,
    });

class $$QuranSurahsTableFilterComposer
    extends Composer<_$AppDatabase, $QuranSurahsTable> {
  $$QuranSurahsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuranSurahsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuranSurahsTable> {
  $$QuranSurahsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuranSurahsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuranSurahsTable> {
  $$QuranSurahsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);
}

class $$QuranSurahsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuranSurahsTable,
          QuranSurah,
          $$QuranSurahsTableFilterComposer,
          $$QuranSurahsTableOrderingComposer,
          $$QuranSurahsTableAnnotationComposer,
          $$QuranSurahsTableCreateCompanionBuilder,
          $$QuranSurahsTableUpdateCompanionBuilder,
          (
            QuranSurah,
            BaseReferences<_$AppDatabase, $QuranSurahsTable, QuranSurah>,
          ),
          QuranSurah,
          PrefetchHooks Function()
        > {
  $$QuranSurahsTableTableManager(_$AppDatabase db, $QuranSurahsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuranSurahsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuranSurahsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuranSurahsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> number = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> type = const Value.absent(),
              }) =>
                  QuranSurahsCompanion(number: number, name: name, type: type),
          createCompanionCallback:
              ({
                Value<int> number = const Value.absent(),
                required String name,
                required String type,
              }) => QuranSurahsCompanion.insert(
                number: number,
                name: name,
                type: type,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuranSurahsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuranSurahsTable,
      QuranSurah,
      $$QuranSurahsTableFilterComposer,
      $$QuranSurahsTableOrderingComposer,
      $$QuranSurahsTableAnnotationComposer,
      $$QuranSurahsTableCreateCompanionBuilder,
      $$QuranSurahsTableUpdateCompanionBuilder,
      (
        QuranSurah,
        BaseReferences<_$AppDatabase, $QuranSurahsTable, QuranSurah>,
      ),
      QuranSurah,
      PrefetchHooks Function()
    >;
typedef $$QuranAyahsTableCreateCompanionBuilder =
    QuranAyahsCompanion Function({
      required int surahId,
      required int number,
      required String content,
      Value<int?> page,
      Value<int?> juz,
      Value<int?> rubId,
      Value<bool> sajda,
      Value<int> rowid,
    });
typedef $$QuranAyahsTableUpdateCompanionBuilder =
    QuranAyahsCompanion Function({
      Value<int> surahId,
      Value<int> number,
      Value<String> content,
      Value<int?> page,
      Value<int?> juz,
      Value<int?> rubId,
      Value<bool> sajda,
      Value<int> rowid,
    });

class $$QuranAyahsTableFilterComposer
    extends Composer<_$AppDatabase, $QuranAyahsTable> {
  $$QuranAyahsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get surahId => $composableBuilder(
    column: $table.surahId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get juz => $composableBuilder(
    column: $table.juz,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rubId => $composableBuilder(
    column: $table.rubId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get sajda => $composableBuilder(
    column: $table.sajda,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuranAyahsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuranAyahsTable> {
  $$QuranAyahsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get surahId => $composableBuilder(
    column: $table.surahId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get juz => $composableBuilder(
    column: $table.juz,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rubId => $composableBuilder(
    column: $table.rubId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get sajda => $composableBuilder(
    column: $table.sajda,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuranAyahsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuranAyahsTable> {
  $$QuranAyahsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get surahId =>
      $composableBuilder(column: $table.surahId, builder: (column) => column);

  GeneratedColumn<int> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get page =>
      $composableBuilder(column: $table.page, builder: (column) => column);

  GeneratedColumn<int> get juz =>
      $composableBuilder(column: $table.juz, builder: (column) => column);

  GeneratedColumn<int> get rubId =>
      $composableBuilder(column: $table.rubId, builder: (column) => column);

  GeneratedColumn<bool> get sajda =>
      $composableBuilder(column: $table.sajda, builder: (column) => column);
}

class $$QuranAyahsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuranAyahsTable,
          QuranAyah,
          $$QuranAyahsTableFilterComposer,
          $$QuranAyahsTableOrderingComposer,
          $$QuranAyahsTableAnnotationComposer,
          $$QuranAyahsTableCreateCompanionBuilder,
          $$QuranAyahsTableUpdateCompanionBuilder,
          (
            QuranAyah,
            BaseReferences<_$AppDatabase, $QuranAyahsTable, QuranAyah>,
          ),
          QuranAyah,
          PrefetchHooks Function()
        > {
  $$QuranAyahsTableTableManager(_$AppDatabase db, $QuranAyahsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuranAyahsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuranAyahsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuranAyahsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> surahId = const Value.absent(),
                Value<int> number = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int?> page = const Value.absent(),
                Value<int?> juz = const Value.absent(),
                Value<int?> rubId = const Value.absent(),
                Value<bool> sajda = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranAyahsCompanion(
                surahId: surahId,
                number: number,
                content: content,
                page: page,
                juz: juz,
                rubId: rubId,
                sajda: sajda,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int surahId,
                required int number,
                required String content,
                Value<int?> page = const Value.absent(),
                Value<int?> juz = const Value.absent(),
                Value<int?> rubId = const Value.absent(),
                Value<bool> sajda = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuranAyahsCompanion.insert(
                surahId: surahId,
                number: number,
                content: content,
                page: page,
                juz: juz,
                rubId: rubId,
                sajda: sajda,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuranAyahsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuranAyahsTable,
      QuranAyah,
      $$QuranAyahsTableFilterComposer,
      $$QuranAyahsTableOrderingComposer,
      $$QuranAyahsTableAnnotationComposer,
      $$QuranAyahsTableCreateCompanionBuilder,
      $$QuranAyahsTableUpdateCompanionBuilder,
      (QuranAyah, BaseReferences<_$AppDatabase, $QuranAyahsTable, QuranAyah>),
      QuranAyah,
      PrefetchHooks Function()
    >;
typedef $$RoutineEventsTableCreateCompanionBuilder =
    RoutineEventsCompanion Function({
      required String id,
      required String activityType,
      required String activityKey,
      required DateTime occurredAt,
      Value<int?> durationSeconds,
      Value<int?> count,
      Value<int> rowid,
    });
typedef $$RoutineEventsTableUpdateCompanionBuilder =
    RoutineEventsCompanion Function({
      Value<String> id,
      Value<String> activityType,
      Value<String> activityKey,
      Value<DateTime> occurredAt,
      Value<int?> durationSeconds,
      Value<int?> count,
      Value<int> rowid,
    });

class $$RoutineEventsTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineEventsTable> {
  $$RoutineEventsTableFilterComposer({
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

  ColumnFilters<String> get activityType => $composableBuilder(
    column: $table.activityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activityKey => $composableBuilder(
    column: $table.activityKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RoutineEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineEventsTable> {
  $$RoutineEventsTableOrderingComposer({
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

  ColumnOrderings<String> get activityType => $composableBuilder(
    column: $table.activityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activityKey => $composableBuilder(
    column: $table.activityKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutineEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineEventsTable> {
  $$RoutineEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get activityType => $composableBuilder(
    column: $table.activityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activityKey => $composableBuilder(
    column: $table.activityKey,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);
}

class $$RoutineEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutineEventsTable,
          RoutineEvent,
          $$RoutineEventsTableFilterComposer,
          $$RoutineEventsTableOrderingComposer,
          $$RoutineEventsTableAnnotationComposer,
          $$RoutineEventsTableCreateCompanionBuilder,
          $$RoutineEventsTableUpdateCompanionBuilder,
          (
            RoutineEvent,
            BaseReferences<_$AppDatabase, $RoutineEventsTable, RoutineEvent>,
          ),
          RoutineEvent,
          PrefetchHooks Function()
        > {
  $$RoutineEventsTableTableManager(_$AppDatabase db, $RoutineEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> activityType = const Value.absent(),
                Value<String> activityKey = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<int?> durationSeconds = const Value.absent(),
                Value<int?> count = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineEventsCompanion(
                id: id,
                activityType: activityType,
                activityKey: activityKey,
                occurredAt: occurredAt,
                durationSeconds: durationSeconds,
                count: count,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String activityType,
                required String activityKey,
                required DateTime occurredAt,
                Value<int?> durationSeconds = const Value.absent(),
                Value<int?> count = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineEventsCompanion.insert(
                id: id,
                activityType: activityType,
                activityKey: activityKey,
                occurredAt: occurredAt,
                durationSeconds: durationSeconds,
                count: count,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RoutineEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutineEventsTable,
      RoutineEvent,
      $$RoutineEventsTableFilterComposer,
      $$RoutineEventsTableOrderingComposer,
      $$RoutineEventsTableAnnotationComposer,
      $$RoutineEventsTableCreateCompanionBuilder,
      $$RoutineEventsTableUpdateCompanionBuilder,
      (
        RoutineEvent,
        BaseReferences<_$AppDatabase, $RoutineEventsTable, RoutineEvent>,
      ),
      RoutineEvent,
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
  $$QuranSurahsTableTableManager get quranSurahs =>
      $$QuranSurahsTableTableManager(_db, _db.quranSurahs);
  $$QuranAyahsTableTableManager get quranAyahs =>
      $$QuranAyahsTableTableManager(_db, _db.quranAyahs);
  $$RoutineEventsTableTableManager get routineEvents =>
      $$RoutineEventsTableTableManager(_db, _db.routineEvents);
}
