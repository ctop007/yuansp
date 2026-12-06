// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SubscribedReposTable extends SubscribedRepos
    with TableInfo<$SubscribedReposTable, SubscribedRepo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubscribedReposTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repoIdMeta = const VerificationMeta('repoId');
  @override
  late final GeneratedColumn<String> repoId = GeneratedColumn<String>(
    'repo_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _mirrorsJsonMeta = const VerificationMeta(
    'mirrorsJson',
  );
  @override
  late final GeneratedColumn<String> mirrorsJson = GeneratedColumn<String>(
    'mirrors_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _sourceCountMeta = const VerificationMeta(
    'sourceCount',
  );
  @override
  late final GeneratedColumn<int> sourceCount = GeneratedColumn<int>(
    'source_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
    'last_synced_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    url,
    repoId,
    name,
    description,
    mirrorsJson,
    sourceCount,
    enabled,
    lastSyncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subscribed_repos';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubscribedRepo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('repo_id')) {
      context.handle(
        _repoIdMeta,
        repoId.isAcceptableOrUnknown(data['repo_id']!, _repoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_repoIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('mirrors_json')) {
      context.handle(
        _mirrorsJsonMeta,
        mirrorsJson.isAcceptableOrUnknown(
          data['mirrors_json']!,
          _mirrorsJsonMeta,
        ),
      );
    }
    if (data.containsKey('source_count')) {
      context.handle(
        _sourceCountMeta,
        sourceCount.isAcceptableOrUnknown(
          data['source_count']!,
          _sourceCountMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastSyncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  SubscribedRepo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubscribedRepo(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      repoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repo_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      mirrorsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mirrors_json'],
      )!,
      sourceCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_count'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      )!,
    );
  }

  @override
  $SubscribedReposTable createAlias(String alias) {
    return $SubscribedReposTable(attachedDatabase, alias);
  }
}

class SubscribedRepo extends DataClass implements Insertable<SubscribedRepo> {
  /// 仓库索引 URL（主键）。
  final String url;

  /// 仓库标识 ID。
  final String repoId;

  /// 仓库名称。
  final String name;

  /// 仓库说明。
  final String description;

  /// 镜像前缀列表 JSON。
  final String mirrorsJson;

  /// 收录的源数量。
  final int sourceCount;

  /// 是否启用。
  final bool enabled;

  /// 最近一次同步时间。
  final DateTime lastSyncedAt;
  const SubscribedRepo({
    required this.url,
    required this.repoId,
    required this.name,
    required this.description,
    required this.mirrorsJson,
    required this.sourceCount,
    required this.enabled,
    required this.lastSyncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['repo_id'] = Variable<String>(repoId);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['mirrors_json'] = Variable<String>(mirrorsJson);
    map['source_count'] = Variable<int>(sourceCount);
    map['enabled'] = Variable<bool>(enabled);
    map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    return map;
  }

  SubscribedReposCompanion toCompanion(bool nullToAbsent) {
    return SubscribedReposCompanion(
      url: Value(url),
      repoId: Value(repoId),
      name: Value(name),
      description: Value(description),
      mirrorsJson: Value(mirrorsJson),
      sourceCount: Value(sourceCount),
      enabled: Value(enabled),
      lastSyncedAt: Value(lastSyncedAt),
    );
  }

  factory SubscribedRepo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubscribedRepo(
      url: serializer.fromJson<String>(json['url']),
      repoId: serializer.fromJson<String>(json['repoId']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      mirrorsJson: serializer.fromJson<String>(json['mirrorsJson']),
      sourceCount: serializer.fromJson<int>(json['sourceCount']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      lastSyncedAt: serializer.fromJson<DateTime>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'repoId': serializer.toJson<String>(repoId),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'mirrorsJson': serializer.toJson<String>(mirrorsJson),
      'sourceCount': serializer.toJson<int>(sourceCount),
      'enabled': serializer.toJson<bool>(enabled),
      'lastSyncedAt': serializer.toJson<DateTime>(lastSyncedAt),
    };
  }

  SubscribedRepo copyWith({
    String? url,
    String? repoId,
    String? name,
    String? description,
    String? mirrorsJson,
    int? sourceCount,
    bool? enabled,
    DateTime? lastSyncedAt,
  }) => SubscribedRepo(
    url: url ?? this.url,
    repoId: repoId ?? this.repoId,
    name: name ?? this.name,
    description: description ?? this.description,
    mirrorsJson: mirrorsJson ?? this.mirrorsJson,
    sourceCount: sourceCount ?? this.sourceCount,
    enabled: enabled ?? this.enabled,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );
  SubscribedRepo copyWithCompanion(SubscribedReposCompanion data) {
    return SubscribedRepo(
      url: data.url.present ? data.url.value : this.url,
      repoId: data.repoId.present ? data.repoId.value : this.repoId,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      mirrorsJson: data.mirrorsJson.present
          ? data.mirrorsJson.value
          : this.mirrorsJson,
      sourceCount: data.sourceCount.present
          ? data.sourceCount.value
          : this.sourceCount,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubscribedRepo(')
          ..write('url: $url, ')
          ..write('repoId: $repoId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('mirrorsJson: $mirrorsJson, ')
          ..write('sourceCount: $sourceCount, ')
          ..write('enabled: $enabled, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    url,
    repoId,
    name,
    description,
    mirrorsJson,
    sourceCount,
    enabled,
    lastSyncedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubscribedRepo &&
          other.url == this.url &&
          other.repoId == this.repoId &&
          other.name == this.name &&
          other.description == this.description &&
          other.mirrorsJson == this.mirrorsJson &&
          other.sourceCount == this.sourceCount &&
          other.enabled == this.enabled &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class SubscribedReposCompanion extends UpdateCompanion<SubscribedRepo> {
  final Value<String> url;
  final Value<String> repoId;
  final Value<String> name;
  final Value<String> description;
  final Value<String> mirrorsJson;
  final Value<int> sourceCount;
  final Value<bool> enabled;
  final Value<DateTime> lastSyncedAt;
  final Value<int> rowid;
  const SubscribedReposCompanion({
    this.url = const Value.absent(),
    this.repoId = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.mirrorsJson = const Value.absent(),
    this.sourceCount = const Value.absent(),
    this.enabled = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubscribedReposCompanion.insert({
    required String url,
    required String repoId,
    required String name,
    this.description = const Value.absent(),
    this.mirrorsJson = const Value.absent(),
    this.sourceCount = const Value.absent(),
    this.enabled = const Value.absent(),
    required DateTime lastSyncedAt,
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       repoId = Value(repoId),
       name = Value(name),
       lastSyncedAt = Value(lastSyncedAt);
  static Insertable<SubscribedRepo> custom({
    Expression<String>? url,
    Expression<String>? repoId,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? mirrorsJson,
    Expression<int>? sourceCount,
    Expression<bool>? enabled,
    Expression<DateTime>? lastSyncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (repoId != null) 'repo_id': repoId,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (mirrorsJson != null) 'mirrors_json': mirrorsJson,
      if (sourceCount != null) 'source_count': sourceCount,
      if (enabled != null) 'enabled': enabled,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubscribedReposCompanion copyWith({
    Value<String>? url,
    Value<String>? repoId,
    Value<String>? name,
    Value<String>? description,
    Value<String>? mirrorsJson,
    Value<int>? sourceCount,
    Value<bool>? enabled,
    Value<DateTime>? lastSyncedAt,
    Value<int>? rowid,
  }) {
    return SubscribedReposCompanion(
      url: url ?? this.url,
      repoId: repoId ?? this.repoId,
      name: name ?? this.name,
      description: description ?? this.description,
      mirrorsJson: mirrorsJson ?? this.mirrorsJson,
      sourceCount: sourceCount ?? this.sourceCount,
      enabled: enabled ?? this.enabled,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (repoId.present) {
      map['repo_id'] = Variable<String>(repoId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (mirrorsJson.present) {
      map['mirrors_json'] = Variable<String>(mirrorsJson.value);
    }
    if (sourceCount.present) {
      map['source_count'] = Variable<int>(sourceCount.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubscribedReposCompanion(')
          ..write('url: $url, ')
          ..write('repoId: $repoId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('mirrorsJson: $mirrorsJson, ')
          ..write('sourceCount: $sourceCount, ')
          ..write('enabled: $enabled, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InstalledSourcesTable extends InstalledSources
    with TableInfo<$InstalledSourcesTable, InstalledSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstalledSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _engineTypeMeta = const VerificationMeta(
    'engineType',
  );
  @override
  late final GeneratedColumn<String> engineType = GeneratedColumn<String>(
    'engine_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manifestJsonMeta = const VerificationMeta(
    'manifestJson',
  );
  @override
  late final GeneratedColumn<String> manifestJson = GeneratedColumn<String>(
    'manifest_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repoUrlMeta = const VerificationMeta(
    'repoUrl',
  );
  @override
  late final GeneratedColumn<String> repoUrl = GeneratedColumn<String>(
    'repo_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isHiddenMeta = const VerificationMeta(
    'isHidden',
  );
  @override
  late final GeneratedColumn<bool> isHidden = GeneratedColumn<bool>(
    'is_hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _installedAtMeta = const VerificationMeta(
    'installedAt',
  );
  @override
  late final GeneratedColumn<DateTime> installedAt = GeneratedColumn<DateTime>(
    'installed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    version,
    engineType,
    manifestJson,
    repoUrl,
    sha256,
    enabled,
    isHidden,
    sortOrder,
    installedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'installed_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<InstalledSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('engine_type')) {
      context.handle(
        _engineTypeMeta,
        engineType.isAcceptableOrUnknown(data['engine_type']!, _engineTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_engineTypeMeta);
    }
    if (data.containsKey('manifest_json')) {
      context.handle(
        _manifestJsonMeta,
        manifestJson.isAcceptableOrUnknown(
          data['manifest_json']!,
          _manifestJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_manifestJsonMeta);
    }
    if (data.containsKey('repo_url')) {
      context.handle(
        _repoUrlMeta,
        repoUrl.isAcceptableOrUnknown(data['repo_url']!, _repoUrlMeta),
      );
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('is_hidden')) {
      context.handle(
        _isHiddenMeta,
        isHidden.isAcceptableOrUnknown(data['is_hidden']!, _isHiddenMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('installed_at')) {
      context.handle(
        _installedAtMeta,
        installedAt.isAcceptableOrUnknown(
          data['installed_at']!,
          _installedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_installedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  InstalledSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstalledSource(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      engineType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}engine_type'],
      )!,
      manifestJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manifest_json'],
      )!,
      repoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repo_url'],
      ),
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      isHidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_hidden'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      installedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}installed_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $InstalledSourcesTable createAlias(String alias) {
    return $InstalledSourcesTable(attachedDatabase, alias);
  }
}

class InstalledSource extends DataClass implements Insertable<InstalledSource> {
  /// 源唯一 ID（主键）。
  final String id;

  /// 源名称。
  final String name;

  /// SemVer 版本号。
  final String version;

  /// 引擎类型字符串（catalog / cms / rule / js / legacyJsV1）。
  final String engineType;

  /// 完整 SourceManifest JSON 序列化内容。
  final String manifestJson;

  /// 所属订阅仓库地址（本地导入为空）。
  final String? repoUrl;

  /// 内容 SHA-256 摘要。
  final String? sha256;

  /// 是否启用该源（用于首页及聚合搜索过滤）。
  final bool enabled;

  /// 是否隐藏为私密模块（长按首页 Logo 才可临时可见）。
  final bool isHidden;

  /// 自定义排序权值。
  final int sortOrder;

  /// 首次安装时间。
  final DateTime installedAt;

  /// 最近更新时间。
  final DateTime updatedAt;
  const InstalledSource({
    required this.id,
    required this.name,
    required this.version,
    required this.engineType,
    required this.manifestJson,
    this.repoUrl,
    this.sha256,
    required this.enabled,
    required this.isHidden,
    required this.sortOrder,
    required this.installedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['version'] = Variable<String>(version);
    map['engine_type'] = Variable<String>(engineType);
    map['manifest_json'] = Variable<String>(manifestJson);
    if (!nullToAbsent || repoUrl != null) {
      map['repo_url'] = Variable<String>(repoUrl);
    }
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['is_hidden'] = Variable<bool>(isHidden);
    map['sort_order'] = Variable<int>(sortOrder);
    map['installed_at'] = Variable<DateTime>(installedAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  InstalledSourcesCompanion toCompanion(bool nullToAbsent) {
    return InstalledSourcesCompanion(
      id: Value(id),
      name: Value(name),
      version: Value(version),
      engineType: Value(engineType),
      manifestJson: Value(manifestJson),
      repoUrl: repoUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(repoUrl),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      enabled: Value(enabled),
      isHidden: Value(isHidden),
      sortOrder: Value(sortOrder),
      installedAt: Value(installedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory InstalledSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstalledSource(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      version: serializer.fromJson<String>(json['version']),
      engineType: serializer.fromJson<String>(json['engineType']),
      manifestJson: serializer.fromJson<String>(json['manifestJson']),
      repoUrl: serializer.fromJson<String?>(json['repoUrl']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      isHidden: serializer.fromJson<bool>(json['isHidden']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      installedAt: serializer.fromJson<DateTime>(json['installedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'version': serializer.toJson<String>(version),
      'engineType': serializer.toJson<String>(engineType),
      'manifestJson': serializer.toJson<String>(manifestJson),
      'repoUrl': serializer.toJson<String?>(repoUrl),
      'sha256': serializer.toJson<String?>(sha256),
      'enabled': serializer.toJson<bool>(enabled),
      'isHidden': serializer.toJson<bool>(isHidden),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'installedAt': serializer.toJson<DateTime>(installedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  InstalledSource copyWith({
    String? id,
    String? name,
    String? version,
    String? engineType,
    String? manifestJson,
    Value<String?> repoUrl = const Value.absent(),
    Value<String?> sha256 = const Value.absent(),
    bool? enabled,
    bool? isHidden,
    int? sortOrder,
    DateTime? installedAt,
    DateTime? updatedAt,
  }) => InstalledSource(
    id: id ?? this.id,
    name: name ?? this.name,
    version: version ?? this.version,
    engineType: engineType ?? this.engineType,
    manifestJson: manifestJson ?? this.manifestJson,
    repoUrl: repoUrl.present ? repoUrl.value : this.repoUrl,
    sha256: sha256.present ? sha256.value : this.sha256,
    enabled: enabled ?? this.enabled,
    isHidden: isHidden ?? this.isHidden,
    sortOrder: sortOrder ?? this.sortOrder,
    installedAt: installedAt ?? this.installedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  InstalledSource copyWithCompanion(InstalledSourcesCompanion data) {
    return InstalledSource(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      version: data.version.present ? data.version.value : this.version,
      engineType: data.engineType.present
          ? data.engineType.value
          : this.engineType,
      manifestJson: data.manifestJson.present
          ? data.manifestJson.value
          : this.manifestJson,
      repoUrl: data.repoUrl.present ? data.repoUrl.value : this.repoUrl,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      isHidden: data.isHidden.present ? data.isHidden.value : this.isHidden,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      installedAt: data.installedAt.present
          ? data.installedAt.value
          : this.installedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InstalledSource(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('engineType: $engineType, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('repoUrl: $repoUrl, ')
          ..write('sha256: $sha256, ')
          ..write('enabled: $enabled, ')
          ..write('isHidden: $isHidden, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    version,
    engineType,
    manifestJson,
    repoUrl,
    sha256,
    enabled,
    isHidden,
    sortOrder,
    installedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledSource &&
          other.id == this.id &&
          other.name == this.name &&
          other.version == this.version &&
          other.engineType == this.engineType &&
          other.manifestJson == this.manifestJson &&
          other.repoUrl == this.repoUrl &&
          other.sha256 == this.sha256 &&
          other.enabled == this.enabled &&
          other.isHidden == this.isHidden &&
          other.sortOrder == this.sortOrder &&
          other.installedAt == this.installedAt &&
          other.updatedAt == this.updatedAt);
}

class InstalledSourcesCompanion extends UpdateCompanion<InstalledSource> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> version;
  final Value<String> engineType;
  final Value<String> manifestJson;
  final Value<String?> repoUrl;
  final Value<String?> sha256;
  final Value<bool> enabled;
  final Value<bool> isHidden;
  final Value<int> sortOrder;
  final Value<DateTime> installedAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const InstalledSourcesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.version = const Value.absent(),
    this.engineType = const Value.absent(),
    this.manifestJson = const Value.absent(),
    this.repoUrl = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.enabled = const Value.absent(),
    this.isHidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InstalledSourcesCompanion.insert({
    required String id,
    required String name,
    required String version,
    required String engineType,
    required String manifestJson,
    this.repoUrl = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.enabled = const Value.absent(),
    this.isHidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required DateTime installedAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       version = Value(version),
       engineType = Value(engineType),
       manifestJson = Value(manifestJson),
       installedAt = Value(installedAt),
       updatedAt = Value(updatedAt);
  static Insertable<InstalledSource> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? version,
    Expression<String>? engineType,
    Expression<String>? manifestJson,
    Expression<String>? repoUrl,
    Expression<String>? sha256,
    Expression<bool>? enabled,
    Expression<bool>? isHidden,
    Expression<int>? sortOrder,
    Expression<DateTime>? installedAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (version != null) 'version': version,
      if (engineType != null) 'engine_type': engineType,
      if (manifestJson != null) 'manifest_json': manifestJson,
      if (repoUrl != null) 'repo_url': repoUrl,
      if (sha256 != null) 'sha256': sha256,
      if (enabled != null) 'enabled': enabled,
      if (isHidden != null) 'is_hidden': isHidden,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (installedAt != null) 'installed_at': installedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InstalledSourcesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? version,
    Value<String>? engineType,
    Value<String>? manifestJson,
    Value<String?>? repoUrl,
    Value<String?>? sha256,
    Value<bool>? enabled,
    Value<bool>? isHidden,
    Value<int>? sortOrder,
    Value<DateTime>? installedAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return InstalledSourcesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      engineType: engineType ?? this.engineType,
      manifestJson: manifestJson ?? this.manifestJson,
      repoUrl: repoUrl ?? this.repoUrl,
      sha256: sha256 ?? this.sha256,
      enabled: enabled ?? this.enabled,
      isHidden: isHidden ?? this.isHidden,
      sortOrder: sortOrder ?? this.sortOrder,
      installedAt: installedAt ?? this.installedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (engineType.present) {
      map['engine_type'] = Variable<String>(engineType.value);
    }
    if (manifestJson.present) {
      map['manifest_json'] = Variable<String>(manifestJson.value);
    }
    if (repoUrl.present) {
      map['repo_url'] = Variable<String>(repoUrl.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (isHidden.present) {
      map['is_hidden'] = Variable<bool>(isHidden.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<DateTime>(installedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstalledSourcesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('engineType: $engineType, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('repoUrl: $repoUrl, ')
          ..write('sha256: $sha256, ')
          ..write('enabled: $enabled, ')
          ..write('isHidden: $isHidden, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WatchHistoriesTable extends WatchHistories
    with TableInfo<$WatchHistoriesTable, WatchHistory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WatchHistoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _videoIdMeta = const VerificationMeta(
    'videoId',
  );
  @override
  late final GeneratedColumn<String> videoId = GeneratedColumn<String>(
    'video_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _episodeTitleMeta = const VerificationMeta(
    'episodeTitle',
  );
  @override
  late final GeneratedColumn<String> episodeTitle = GeneratedColumn<String>(
    'episode_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _routeIndexMeta = const VerificationMeta(
    'routeIndex',
  );
  @override
  late final GeneratedColumn<int> routeIndex = GeneratedColumn<int>(
    'route_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isShortVideoMeta = const VerificationMeta(
    'isShortVideo',
  );
  @override
  late final GeneratedColumn<bool> isShortVideo = GeneratedColumn<bool>(
    'is_short_video',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_short_video" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _extraJsonMeta = const VerificationMeta(
    'extraJson',
  );
  @override
  late final GeneratedColumn<String> extraJson = GeneratedColumn<String>(
    'extra_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    videoId,
    title,
    coverUrl,
    episodeId,
    episodeTitle,
    routeIndex,
    positionMs,
    durationMs,
    isShortVideo,
    extraJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'watch_histories';
  @override
  VerificationContext validateIntegrity(
    Insertable<WatchHistory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('video_id')) {
      context.handle(
        _videoIdMeta,
        videoId.isAcceptableOrUnknown(data['video_id']!, _videoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_videoIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    }
    if (data.containsKey('episode_title')) {
      context.handle(
        _episodeTitleMeta,
        episodeTitle.isAcceptableOrUnknown(
          data['episode_title']!,
          _episodeTitleMeta,
        ),
      );
    }
    if (data.containsKey('route_index')) {
      context.handle(
        _routeIndexMeta,
        routeIndex.isAcceptableOrUnknown(data['route_index']!, _routeIndexMeta),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('is_short_video')) {
      context.handle(
        _isShortVideoMeta,
        isShortVideo.isAcceptableOrUnknown(
          data['is_short_video']!,
          _isShortVideoMeta,
        ),
      );
    }
    if (data.containsKey('extra_json')) {
      context.handle(
        _extraJsonMeta,
        extraJson.isAcceptableOrUnknown(data['extra_json']!, _extraJsonMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WatchHistory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WatchHistory(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      videoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}video_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      episodeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_title'],
      )!,
      routeIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}route_index'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      isShortVideo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_short_video'],
      )!,
      extraJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extra_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $WatchHistoriesTable createAlias(String alias) {
    return $WatchHistoriesTable(attachedDatabase, alias);
  }
}

class WatchHistory extends DataClass implements Insertable<WatchHistory> {
  /// 复合主键（sourceId::videoId）。
  final String id;

  /// 所属源 ID。
  final String sourceId;

  /// 影片 ID。
  final String videoId;

  /// 影片标题。
  final String title;

  /// 封面地址。
  final String? coverUrl;

  /// 上次观看的剧集 ID。
  final String episodeId;

  /// 上次观看的剧集名称。
  final String episodeTitle;

  /// 上次选中的播放线路索引。
  final int routeIndex;

  /// 已播放毫秒数。
  final int positionMs;

  /// 影片总毫秒数。
  final int durationMs;

  /// 是否为短视频流。
  final bool isShortVideo;

  /// 附加卡片 JSON（用于历史列表快速重建详情入口）。
  final String extraJson;

  /// 最近播放时间戳。
  final DateTime updatedAt;
  const WatchHistory({
    required this.id,
    required this.sourceId,
    required this.videoId,
    required this.title,
    this.coverUrl,
    required this.episodeId,
    required this.episodeTitle,
    required this.routeIndex,
    required this.positionMs,
    required this.durationMs,
    required this.isShortVideo,
    required this.extraJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['video_id'] = Variable<String>(videoId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    map['episode_id'] = Variable<String>(episodeId);
    map['episode_title'] = Variable<String>(episodeTitle);
    map['route_index'] = Variable<int>(routeIndex);
    map['position_ms'] = Variable<int>(positionMs);
    map['duration_ms'] = Variable<int>(durationMs);
    map['is_short_video'] = Variable<bool>(isShortVideo);
    map['extra_json'] = Variable<String>(extraJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  WatchHistoriesCompanion toCompanion(bool nullToAbsent) {
    return WatchHistoriesCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      videoId: Value(videoId),
      title: Value(title),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      episodeId: Value(episodeId),
      episodeTitle: Value(episodeTitle),
      routeIndex: Value(routeIndex),
      positionMs: Value(positionMs),
      durationMs: Value(durationMs),
      isShortVideo: Value(isShortVideo),
      extraJson: Value(extraJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory WatchHistory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WatchHistory(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      videoId: serializer.fromJson<String>(json['videoId']),
      title: serializer.fromJson<String>(json['title']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      episodeId: serializer.fromJson<String>(json['episodeId']),
      episodeTitle: serializer.fromJson<String>(json['episodeTitle']),
      routeIndex: serializer.fromJson<int>(json['routeIndex']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      isShortVideo: serializer.fromJson<bool>(json['isShortVideo']),
      extraJson: serializer.fromJson<String>(json['extraJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'videoId': serializer.toJson<String>(videoId),
      'title': serializer.toJson<String>(title),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'episodeId': serializer.toJson<String>(episodeId),
      'episodeTitle': serializer.toJson<String>(episodeTitle),
      'routeIndex': serializer.toJson<int>(routeIndex),
      'positionMs': serializer.toJson<int>(positionMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'isShortVideo': serializer.toJson<bool>(isShortVideo),
      'extraJson': serializer.toJson<String>(extraJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  WatchHistory copyWith({
    String? id,
    String? sourceId,
    String? videoId,
    String? title,
    Value<String?> coverUrl = const Value.absent(),
    String? episodeId,
    String? episodeTitle,
    int? routeIndex,
    int? positionMs,
    int? durationMs,
    bool? isShortVideo,
    String? extraJson,
    DateTime? updatedAt,
  }) => WatchHistory(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    videoId: videoId ?? this.videoId,
    title: title ?? this.title,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    episodeId: episodeId ?? this.episodeId,
    episodeTitle: episodeTitle ?? this.episodeTitle,
    routeIndex: routeIndex ?? this.routeIndex,
    positionMs: positionMs ?? this.positionMs,
    durationMs: durationMs ?? this.durationMs,
    isShortVideo: isShortVideo ?? this.isShortVideo,
    extraJson: extraJson ?? this.extraJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  WatchHistory copyWithCompanion(WatchHistoriesCompanion data) {
    return WatchHistory(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      videoId: data.videoId.present ? data.videoId.value : this.videoId,
      title: data.title.present ? data.title.value : this.title,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      episodeTitle: data.episodeTitle.present
          ? data.episodeTitle.value
          : this.episodeTitle,
      routeIndex: data.routeIndex.present
          ? data.routeIndex.value
          : this.routeIndex,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      isShortVideo: data.isShortVideo.present
          ? data.isShortVideo.value
          : this.isShortVideo,
      extraJson: data.extraJson.present ? data.extraJson.value : this.extraJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WatchHistory(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('routeIndex: $routeIndex, ')
          ..write('positionMs: $positionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('isShortVideo: $isShortVideo, ')
          ..write('extraJson: $extraJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceId,
    videoId,
    title,
    coverUrl,
    episodeId,
    episodeTitle,
    routeIndex,
    positionMs,
    durationMs,
    isShortVideo,
    extraJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WatchHistory &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.videoId == this.videoId &&
          other.title == this.title &&
          other.coverUrl == this.coverUrl &&
          other.episodeId == this.episodeId &&
          other.episodeTitle == this.episodeTitle &&
          other.routeIndex == this.routeIndex &&
          other.positionMs == this.positionMs &&
          other.durationMs == this.durationMs &&
          other.isShortVideo == this.isShortVideo &&
          other.extraJson == this.extraJson &&
          other.updatedAt == this.updatedAt);
}

class WatchHistoriesCompanion extends UpdateCompanion<WatchHistory> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String> videoId;
  final Value<String> title;
  final Value<String?> coverUrl;
  final Value<String> episodeId;
  final Value<String> episodeTitle;
  final Value<int> routeIndex;
  final Value<int> positionMs;
  final Value<int> durationMs;
  final Value<bool> isShortVideo;
  final Value<String> extraJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const WatchHistoriesCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.videoId = const Value.absent(),
    this.title = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.routeIndex = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isShortVideo = const Value.absent(),
    this.extraJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WatchHistoriesCompanion.insert({
    required String id,
    required String sourceId,
    required String videoId,
    required String title,
    this.coverUrl = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.routeIndex = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isShortVideo = const Value.absent(),
    this.extraJson = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       videoId = Value(videoId),
       title = Value(title),
       updatedAt = Value(updatedAt);
  static Insertable<WatchHistory> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? videoId,
    Expression<String>? title,
    Expression<String>? coverUrl,
    Expression<String>? episodeId,
    Expression<String>? episodeTitle,
    Expression<int>? routeIndex,
    Expression<int>? positionMs,
    Expression<int>? durationMs,
    Expression<bool>? isShortVideo,
    Expression<String>? extraJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (videoId != null) 'video_id': videoId,
      if (title != null) 'title': title,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (episodeId != null) 'episode_id': episodeId,
      if (episodeTitle != null) 'episode_title': episodeTitle,
      if (routeIndex != null) 'route_index': routeIndex,
      if (positionMs != null) 'position_ms': positionMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (isShortVideo != null) 'is_short_video': isShortVideo,
      if (extraJson != null) 'extra_json': extraJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WatchHistoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String>? videoId,
    Value<String>? title,
    Value<String?>? coverUrl,
    Value<String>? episodeId,
    Value<String>? episodeTitle,
    Value<int>? routeIndex,
    Value<int>? positionMs,
    Value<int>? durationMs,
    Value<bool>? isShortVideo,
    Value<String>? extraJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return WatchHistoriesCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      videoId: videoId ?? this.videoId,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      episodeId: episodeId ?? this.episodeId,
      episodeTitle: episodeTitle ?? this.episodeTitle,
      routeIndex: routeIndex ?? this.routeIndex,
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      isShortVideo: isShortVideo ?? this.isShortVideo,
      extraJson: extraJson ?? this.extraJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (videoId.present) {
      map['video_id'] = Variable<String>(videoId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (episodeTitle.present) {
      map['episode_title'] = Variable<String>(episodeTitle.value);
    }
    if (routeIndex.present) {
      map['route_index'] = Variable<int>(routeIndex.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (isShortVideo.present) {
      map['is_short_video'] = Variable<bool>(isShortVideo.value);
    }
    if (extraJson.present) {
      map['extra_json'] = Variable<String>(extraJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WatchHistoriesCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('episodeId: $episodeId, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('routeIndex: $routeIndex, ')
          ..write('positionMs: $positionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('isShortVideo: $isShortVideo, ')
          ..write('extraJson: $extraJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoritesTable extends Favorites
    with TableInfo<$FavoritesTable, Favorite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _videoIdMeta = const VerificationMeta(
    'videoId',
  );
  @override
  late final GeneratedColumn<String> videoId = GeneratedColumn<String>(
    'video_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<String> score = GeneratedColumn<String>(
    'score',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isShortVideoMeta = const VerificationMeta(
    'isShortVideo',
  );
  @override
  late final GeneratedColumn<bool> isShortVideo = GeneratedColumn<bool>(
    'is_short_video',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_short_video" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _extraJsonMeta = const VerificationMeta(
    'extraJson',
  );
  @override
  late final GeneratedColumn<String> extraJson = GeneratedColumn<String>(
    'extra_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    videoId,
    title,
    coverUrl,
    subtitle,
    score,
    isShortVideo,
    pinned,
    extraJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  VerificationContext validateIntegrity(
    Insertable<Favorite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('video_id')) {
      context.handle(
        _videoIdMeta,
        videoId.isAcceptableOrUnknown(data['video_id']!, _videoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_videoIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    }
    if (data.containsKey('score')) {
      context.handle(
        _scoreMeta,
        score.isAcceptableOrUnknown(data['score']!, _scoreMeta),
      );
    }
    if (data.containsKey('is_short_video')) {
      context.handle(
        _isShortVideoMeta,
        isShortVideo.isAcceptableOrUnknown(
          data['is_short_video']!,
          _isShortVideoMeta,
        ),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('extra_json')) {
      context.handle(
        _extraJsonMeta,
        extraJson.isAcceptableOrUnknown(data['extra_json']!, _extraJsonMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Favorite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Favorite(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      videoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}video_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      ),
      score: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}score'],
      ),
      isShortVideo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_short_video'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      extraJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extra_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $FavoritesTable createAlias(String alias) {
    return $FavoritesTable(attachedDatabase, alias);
  }
}

class Favorite extends DataClass implements Insertable<Favorite> {
  /// 复合主键（sourceId::videoId）。
  final String id;

  /// 所属源 ID。
  final String sourceId;

  /// 影片 ID。
  final String videoId;

  /// 影片标题。
  final String title;

  /// 封面地址。
  final String? coverUrl;

  /// 副标题或更新备注。
  final String? subtitle;

  /// 评分文本。
  final String? score;

  /// 是否短视频。
  final bool isShortVideo;

  /// 是否置顶。
  final bool pinned;

  /// 完整 MediaItem 序列化 JSON。
  final String extraJson;

  /// 收藏时间。
  final DateTime createdAt;
  const Favorite({
    required this.id,
    required this.sourceId,
    required this.videoId,
    required this.title,
    this.coverUrl,
    this.subtitle,
    this.score,
    required this.isShortVideo,
    required this.pinned,
    required this.extraJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['video_id'] = Variable<String>(videoId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || subtitle != null) {
      map['subtitle'] = Variable<String>(subtitle);
    }
    if (!nullToAbsent || score != null) {
      map['score'] = Variable<String>(score);
    }
    map['is_short_video'] = Variable<bool>(isShortVideo);
    map['pinned'] = Variable<bool>(pinned);
    map['extra_json'] = Variable<String>(extraJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  FavoritesCompanion toCompanion(bool nullToAbsent) {
    return FavoritesCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      videoId: Value(videoId),
      title: Value(title),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      subtitle: subtitle == null && nullToAbsent
          ? const Value.absent()
          : Value(subtitle),
      score: score == null && nullToAbsent
          ? const Value.absent()
          : Value(score),
      isShortVideo: Value(isShortVideo),
      pinned: Value(pinned),
      extraJson: Value(extraJson),
      createdAt: Value(createdAt),
    );
  }

  factory Favorite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Favorite(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      videoId: serializer.fromJson<String>(json['videoId']),
      title: serializer.fromJson<String>(json['title']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      subtitle: serializer.fromJson<String?>(json['subtitle']),
      score: serializer.fromJson<String?>(json['score']),
      isShortVideo: serializer.fromJson<bool>(json['isShortVideo']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      extraJson: serializer.fromJson<String>(json['extraJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'videoId': serializer.toJson<String>(videoId),
      'title': serializer.toJson<String>(title),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'subtitle': serializer.toJson<String?>(subtitle),
      'score': serializer.toJson<String?>(score),
      'isShortVideo': serializer.toJson<bool>(isShortVideo),
      'pinned': serializer.toJson<bool>(pinned),
      'extraJson': serializer.toJson<String>(extraJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Favorite copyWith({
    String? id,
    String? sourceId,
    String? videoId,
    String? title,
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> subtitle = const Value.absent(),
    Value<String?> score = const Value.absent(),
    bool? isShortVideo,
    bool? pinned,
    String? extraJson,
    DateTime? createdAt,
  }) => Favorite(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    videoId: videoId ?? this.videoId,
    title: title ?? this.title,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    subtitle: subtitle.present ? subtitle.value : this.subtitle,
    score: score.present ? score.value : this.score,
    isShortVideo: isShortVideo ?? this.isShortVideo,
    pinned: pinned ?? this.pinned,
    extraJson: extraJson ?? this.extraJson,
    createdAt: createdAt ?? this.createdAt,
  );
  Favorite copyWithCompanion(FavoritesCompanion data) {
    return Favorite(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      videoId: data.videoId.present ? data.videoId.value : this.videoId,
      title: data.title.present ? data.title.value : this.title,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      score: data.score.present ? data.score.value : this.score,
      isShortVideo: data.isShortVideo.present
          ? data.isShortVideo.value
          : this.isShortVideo,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      extraJson: data.extraJson.present ? data.extraJson.value : this.extraJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Favorite(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('subtitle: $subtitle, ')
          ..write('score: $score, ')
          ..write('isShortVideo: $isShortVideo, ')
          ..write('pinned: $pinned, ')
          ..write('extraJson: $extraJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceId,
    videoId,
    title,
    coverUrl,
    subtitle,
    score,
    isShortVideo,
    pinned,
    extraJson,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Favorite &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.videoId == this.videoId &&
          other.title == this.title &&
          other.coverUrl == this.coverUrl &&
          other.subtitle == this.subtitle &&
          other.score == this.score &&
          other.isShortVideo == this.isShortVideo &&
          other.pinned == this.pinned &&
          other.extraJson == this.extraJson &&
          other.createdAt == this.createdAt);
}

class FavoritesCompanion extends UpdateCompanion<Favorite> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String> videoId;
  final Value<String> title;
  final Value<String?> coverUrl;
  final Value<String?> subtitle;
  final Value<String?> score;
  final Value<bool> isShortVideo;
  final Value<bool> pinned;
  final Value<String> extraJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const FavoritesCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.videoId = const Value.absent(),
    this.title = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.score = const Value.absent(),
    this.isShortVideo = const Value.absent(),
    this.pinned = const Value.absent(),
    this.extraJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoritesCompanion.insert({
    required String id,
    required String sourceId,
    required String videoId,
    required String title,
    this.coverUrl = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.score = const Value.absent(),
    this.isShortVideo = const Value.absent(),
    this.pinned = const Value.absent(),
    this.extraJson = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       videoId = Value(videoId),
       title = Value(title),
       createdAt = Value(createdAt);
  static Insertable<Favorite> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? videoId,
    Expression<String>? title,
    Expression<String>? coverUrl,
    Expression<String>? subtitle,
    Expression<String>? score,
    Expression<bool>? isShortVideo,
    Expression<bool>? pinned,
    Expression<String>? extraJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (videoId != null) 'video_id': videoId,
      if (title != null) 'title': title,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (subtitle != null) 'subtitle': subtitle,
      if (score != null) 'score': score,
      if (isShortVideo != null) 'is_short_video': isShortVideo,
      if (pinned != null) 'pinned': pinned,
      if (extraJson != null) 'extra_json': extraJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoritesCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String>? videoId,
    Value<String>? title,
    Value<String?>? coverUrl,
    Value<String?>? subtitle,
    Value<String?>? score,
    Value<bool>? isShortVideo,
    Value<bool>? pinned,
    Value<String>? extraJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return FavoritesCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      videoId: videoId ?? this.videoId,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      subtitle: subtitle ?? this.subtitle,
      score: score ?? this.score,
      isShortVideo: isShortVideo ?? this.isShortVideo,
      pinned: pinned ?? this.pinned,
      extraJson: extraJson ?? this.extraJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (videoId.present) {
      map['video_id'] = Variable<String>(videoId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (score.present) {
      map['score'] = Variable<String>(score.value);
    }
    if (isShortVideo.present) {
      map['is_short_video'] = Variable<bool>(isShortVideo.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (extraJson.present) {
      map['extra_json'] = Variable<String>(extraJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritesCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('subtitle: $subtitle, ')
          ..write('score: $score, ')
          ..write('isShortVideo: $isShortVideo, ')
          ..write('pinned: $pinned, ')
          ..write('extraJson: $extraJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SearchHistoriesTable extends SearchHistories
    with TableInfo<$SearchHistoriesTable, SearchHistory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SearchHistoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keywordMeta = const VerificationMeta(
    'keyword',
  );
  @override
  late final GeneratedColumn<String> keyword = GeneratedColumn<String>(
    'keyword',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _searchedAtMeta = const VerificationMeta(
    'searchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> searchedAt = GeneratedColumn<DateTime>(
    'searched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [keyword, searchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'search_histories';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchHistory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('keyword')) {
      context.handle(
        _keywordMeta,
        keyword.isAcceptableOrUnknown(data['keyword']!, _keywordMeta),
      );
    } else if (isInserting) {
      context.missing(_keywordMeta);
    }
    if (data.containsKey('searched_at')) {
      context.handle(
        _searchedAtMeta,
        searchedAt.isAcceptableOrUnknown(data['searched_at']!, _searchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_searchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {keyword};
  @override
  SearchHistory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchHistory(
      keyword: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}keyword'],
      )!,
      searchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}searched_at'],
      )!,
    );
  }

  @override
  $SearchHistoriesTable createAlias(String alias) {
    return $SearchHistoriesTable(attachedDatabase, alias);
  }
}

class SearchHistory extends DataClass implements Insertable<SearchHistory> {
  /// 搜索关键词（主键）。
  final String keyword;

  /// 搜索时间。
  final DateTime searchedAt;
  const SearchHistory({required this.keyword, required this.searchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['keyword'] = Variable<String>(keyword);
    map['searched_at'] = Variable<DateTime>(searchedAt);
    return map;
  }

  SearchHistoriesCompanion toCompanion(bool nullToAbsent) {
    return SearchHistoriesCompanion(
      keyword: Value(keyword),
      searchedAt: Value(searchedAt),
    );
  }

  factory SearchHistory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchHistory(
      keyword: serializer.fromJson<String>(json['keyword']),
      searchedAt: serializer.fromJson<DateTime>(json['searchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'keyword': serializer.toJson<String>(keyword),
      'searchedAt': serializer.toJson<DateTime>(searchedAt),
    };
  }

  SearchHistory copyWith({String? keyword, DateTime? searchedAt}) =>
      SearchHistory(
        keyword: keyword ?? this.keyword,
        searchedAt: searchedAt ?? this.searchedAt,
      );
  SearchHistory copyWithCompanion(SearchHistoriesCompanion data) {
    return SearchHistory(
      keyword: data.keyword.present ? data.keyword.value : this.keyword,
      searchedAt: data.searchedAt.present
          ? data.searchedAt.value
          : this.searchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchHistory(')
          ..write('keyword: $keyword, ')
          ..write('searchedAt: $searchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(keyword, searchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchHistory &&
          other.keyword == this.keyword &&
          other.searchedAt == this.searchedAt);
}

class SearchHistoriesCompanion extends UpdateCompanion<SearchHistory> {
  final Value<String> keyword;
  final Value<DateTime> searchedAt;
  final Value<int> rowid;
  const SearchHistoriesCompanion({
    this.keyword = const Value.absent(),
    this.searchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SearchHistoriesCompanion.insert({
    required String keyword,
    required DateTime searchedAt,
    this.rowid = const Value.absent(),
  }) : keyword = Value(keyword),
       searchedAt = Value(searchedAt);
  static Insertable<SearchHistory> custom({
    Expression<String>? keyword,
    Expression<DateTime>? searchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (keyword != null) 'keyword': keyword,
      if (searchedAt != null) 'searched_at': searchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SearchHistoriesCompanion copyWith({
    Value<String>? keyword,
    Value<DateTime>? searchedAt,
    Value<int>? rowid,
  }) {
    return SearchHistoriesCompanion(
      keyword: keyword ?? this.keyword,
      searchedAt: searchedAt ?? this.searchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (keyword.present) {
      map['keyword'] = Variable<String>(keyword.value);
    }
    if (searchedAt.present) {
      map['searched_at'] = Variable<DateTime>(searchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SearchHistoriesCompanion(')
          ..write('keyword: $keyword, ')
          ..write('searchedAt: $searchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadRecordsTable extends DownloadRecords
    with TableInfo<$DownloadRecordsTable, DownloadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _videoIdMeta = const VerificationMeta(
    'videoId',
  );
  @override
  late final GeneratedColumn<String> videoId = GeneratedColumn<String>(
    'video_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  @override
  late final GeneratedColumn<String> episodeId = GeneratedColumn<String>(
    'episode_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeTitleMeta = const VerificationMeta(
    'episodeTitle',
  );
  @override
  late final GeneratedColumn<String> episodeTitle = GeneratedColumn<String>(
    'episode_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<double> progress = GeneratedColumn<double>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _downloadedBytesMeta = const VerificationMeta(
    'downloadedBytes',
  );
  @override
  late final GeneratedColumn<int> downloadedBytes = GeneratedColumn<int>(
    'downloaded_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalSegmentsMeta = const VerificationMeta(
    'totalSegments',
  );
  @override
  late final GeneratedColumn<int> totalSegments = GeneratedColumn<int>(
    'total_segments',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedSegmentsMeta = const VerificationMeta(
    'completedSegments',
  );
  @override
  late final GeneratedColumn<int> completedSegments = GeneratedColumn<int>(
    'completed_segments',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    taskId,
    sourceId,
    videoId,
    episodeId,
    title,
    episodeTitle,
    coverUrl,
    sourceUrl,
    localPath,
    status,
    progress,
    downloadedBytes,
    totalBytes,
    totalSegments,
    completedSegments,
    errorMessage,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'download_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('video_id')) {
      context.handle(
        _videoIdMeta,
        videoId.isAcceptableOrUnknown(data['video_id']!, _videoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_videoIdMeta);
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('episode_title')) {
      context.handle(
        _episodeTitleMeta,
        episodeTitle.isAcceptableOrUnknown(
          data['episode_title']!,
          _episodeTitleMeta,
        ),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    }
    if (data.containsKey('downloaded_bytes')) {
      context.handle(
        _downloadedBytesMeta,
        downloadedBytes.isAcceptableOrUnknown(
          data['downloaded_bytes']!,
          _downloadedBytesMeta,
        ),
      );
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    }
    if (data.containsKey('total_segments')) {
      context.handle(
        _totalSegmentsMeta,
        totalSegments.isAcceptableOrUnknown(
          data['total_segments']!,
          _totalSegmentsMeta,
        ),
      );
    }
    if (data.containsKey('completed_segments')) {
      context.handle(
        _completedSegmentsMeta,
        completedSegments.isAcceptableOrUnknown(
          data['completed_segments']!,
          _completedSegmentsMeta,
        ),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {taskId};
  @override
  DownloadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRecord(
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      videoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}video_id'],
      )!,
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      episodeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_title'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progress'],
      )!,
      downloadedBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}downloaded_bytes'],
      )!,
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      totalSegments: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_segments'],
      )!,
      completedSegments: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_segments'],
      )!,
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DownloadRecordsTable createAlias(String alias) {
    return $DownloadRecordsTable(attachedDatabase, alias);
  }
}

class DownloadRecord extends DataClass implements Insertable<DownloadRecord> {
  /// 任务唯一 ID。
  final String taskId;

  /// 所属源 ID。
  final String sourceId;

  /// 视频 ID。
  final String videoId;

  /// 剧集 ID。
  final String episodeId;

  /// 影片标题。
  final String title;

  /// 剧集名称。
  final String episodeTitle;

  /// 封面地址。
  final String? coverUrl;

  /// 原始流地址。
  final String sourceUrl;

  /// 本地已完成媒体文件入口路径。
  final String? localPath;

  /// 任务状态字符串。
  final String status;

  /// 进度（0.0 ~ 1.0）。
  final double progress;

  /// 已下载字节数。
  final int downloadedBytes;

  /// 总字节数。
  final int totalBytes;

  /// HLS 总分片数。
  final int totalSegments;

  /// HLS 已完成分片数。
  final int completedSegments;

  /// 错误描述。
  final String? errorMessage;

  /// 创建时间。
  final DateTime createdAt;

  /// 更新时间。
  final DateTime updatedAt;
  const DownloadRecord({
    required this.taskId,
    required this.sourceId,
    required this.videoId,
    required this.episodeId,
    required this.title,
    required this.episodeTitle,
    this.coverUrl,
    required this.sourceUrl,
    this.localPath,
    required this.status,
    required this.progress,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.totalSegments,
    required this.completedSegments,
    this.errorMessage,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['task_id'] = Variable<String>(taskId);
    map['source_id'] = Variable<String>(sourceId);
    map['video_id'] = Variable<String>(videoId);
    map['episode_id'] = Variable<String>(episodeId);
    map['title'] = Variable<String>(title);
    map['episode_title'] = Variable<String>(episodeTitle);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    map['source_url'] = Variable<String>(sourceUrl);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    map['status'] = Variable<String>(status);
    map['progress'] = Variable<double>(progress);
    map['downloaded_bytes'] = Variable<int>(downloadedBytes);
    map['total_bytes'] = Variable<int>(totalBytes);
    map['total_segments'] = Variable<int>(totalSegments);
    map['completed_segments'] = Variable<int>(completedSegments);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DownloadRecordsCompanion toCompanion(bool nullToAbsent) {
    return DownloadRecordsCompanion(
      taskId: Value(taskId),
      sourceId: Value(sourceId),
      videoId: Value(videoId),
      episodeId: Value(episodeId),
      title: Value(title),
      episodeTitle: Value(episodeTitle),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      sourceUrl: Value(sourceUrl),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      status: Value(status),
      progress: Value(progress),
      downloadedBytes: Value(downloadedBytes),
      totalBytes: Value(totalBytes),
      totalSegments: Value(totalSegments),
      completedSegments: Value(completedSegments),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory DownloadRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRecord(
      taskId: serializer.fromJson<String>(json['taskId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      videoId: serializer.fromJson<String>(json['videoId']),
      episodeId: serializer.fromJson<String>(json['episodeId']),
      title: serializer.fromJson<String>(json['title']),
      episodeTitle: serializer.fromJson<String>(json['episodeTitle']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      status: serializer.fromJson<String>(json['status']),
      progress: serializer.fromJson<double>(json['progress']),
      downloadedBytes: serializer.fromJson<int>(json['downloadedBytes']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      totalSegments: serializer.fromJson<int>(json['totalSegments']),
      completedSegments: serializer.fromJson<int>(json['completedSegments']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'taskId': serializer.toJson<String>(taskId),
      'sourceId': serializer.toJson<String>(sourceId),
      'videoId': serializer.toJson<String>(videoId),
      'episodeId': serializer.toJson<String>(episodeId),
      'title': serializer.toJson<String>(title),
      'episodeTitle': serializer.toJson<String>(episodeTitle),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'localPath': serializer.toJson<String?>(localPath),
      'status': serializer.toJson<String>(status),
      'progress': serializer.toJson<double>(progress),
      'downloadedBytes': serializer.toJson<int>(downloadedBytes),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'totalSegments': serializer.toJson<int>(totalSegments),
      'completedSegments': serializer.toJson<int>(completedSegments),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DownloadRecord copyWith({
    String? taskId,
    String? sourceId,
    String? videoId,
    String? episodeId,
    String? title,
    String? episodeTitle,
    Value<String?> coverUrl = const Value.absent(),
    String? sourceUrl,
    Value<String?> localPath = const Value.absent(),
    String? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    int? totalSegments,
    int? completedSegments,
    Value<String?> errorMessage = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => DownloadRecord(
    taskId: taskId ?? this.taskId,
    sourceId: sourceId ?? this.sourceId,
    videoId: videoId ?? this.videoId,
    episodeId: episodeId ?? this.episodeId,
    title: title ?? this.title,
    episodeTitle: episodeTitle ?? this.episodeTitle,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    sourceUrl: sourceUrl ?? this.sourceUrl,
    localPath: localPath.present ? localPath.value : this.localPath,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    downloadedBytes: downloadedBytes ?? this.downloadedBytes,
    totalBytes: totalBytes ?? this.totalBytes,
    totalSegments: totalSegments ?? this.totalSegments,
    completedSegments: completedSegments ?? this.completedSegments,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DownloadRecord copyWithCompanion(DownloadRecordsCompanion data) {
    return DownloadRecord(
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      videoId: data.videoId.present ? data.videoId.value : this.videoId,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      title: data.title.present ? data.title.value : this.title,
      episodeTitle: data.episodeTitle.present
          ? data.episodeTitle.value
          : this.episodeTitle,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      status: data.status.present ? data.status.value : this.status,
      progress: data.progress.present ? data.progress.value : this.progress,
      downloadedBytes: data.downloadedBytes.present
          ? data.downloadedBytes.value
          : this.downloadedBytes,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      totalSegments: data.totalSegments.present
          ? data.totalSegments.value
          : this.totalSegments,
      completedSegments: data.completedSegments.present
          ? data.completedSegments.value
          : this.completedSegments,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRecord(')
          ..write('taskId: $taskId, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('episodeId: $episodeId, ')
          ..write('title: $title, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('localPath: $localPath, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('totalSegments: $totalSegments, ')
          ..write('completedSegments: $completedSegments, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    taskId,
    sourceId,
    videoId,
    episodeId,
    title,
    episodeTitle,
    coverUrl,
    sourceUrl,
    localPath,
    status,
    progress,
    downloadedBytes,
    totalBytes,
    totalSegments,
    completedSegments,
    errorMessage,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRecord &&
          other.taskId == this.taskId &&
          other.sourceId == this.sourceId &&
          other.videoId == this.videoId &&
          other.episodeId == this.episodeId &&
          other.title == this.title &&
          other.episodeTitle == this.episodeTitle &&
          other.coverUrl == this.coverUrl &&
          other.sourceUrl == this.sourceUrl &&
          other.localPath == this.localPath &&
          other.status == this.status &&
          other.progress == this.progress &&
          other.downloadedBytes == this.downloadedBytes &&
          other.totalBytes == this.totalBytes &&
          other.totalSegments == this.totalSegments &&
          other.completedSegments == this.completedSegments &&
          other.errorMessage == this.errorMessage &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class DownloadRecordsCompanion extends UpdateCompanion<DownloadRecord> {
  final Value<String> taskId;
  final Value<String> sourceId;
  final Value<String> videoId;
  final Value<String> episodeId;
  final Value<String> title;
  final Value<String> episodeTitle;
  final Value<String?> coverUrl;
  final Value<String> sourceUrl;
  final Value<String?> localPath;
  final Value<String> status;
  final Value<double> progress;
  final Value<int> downloadedBytes;
  final Value<int> totalBytes;
  final Value<int> totalSegments;
  final Value<int> completedSegments;
  final Value<String?> errorMessage;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DownloadRecordsCompanion({
    this.taskId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.videoId = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.title = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.localPath = const Value.absent(),
    this.status = const Value.absent(),
    this.progress = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.totalSegments = const Value.absent(),
    this.completedSegments = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadRecordsCompanion.insert({
    required String taskId,
    required String sourceId,
    required String videoId,
    this.episodeId = const Value.absent(),
    required String title,
    this.episodeTitle = const Value.absent(),
    this.coverUrl = const Value.absent(),
    required String sourceUrl,
    this.localPath = const Value.absent(),
    required String status,
    this.progress = const Value.absent(),
    this.downloadedBytes = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.totalSegments = const Value.absent(),
    this.completedSegments = const Value.absent(),
    this.errorMessage = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : taskId = Value(taskId),
       sourceId = Value(sourceId),
       videoId = Value(videoId),
       title = Value(title),
       sourceUrl = Value(sourceUrl),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<DownloadRecord> custom({
    Expression<String>? taskId,
    Expression<String>? sourceId,
    Expression<String>? videoId,
    Expression<String>? episodeId,
    Expression<String>? title,
    Expression<String>? episodeTitle,
    Expression<String>? coverUrl,
    Expression<String>? sourceUrl,
    Expression<String>? localPath,
    Expression<String>? status,
    Expression<double>? progress,
    Expression<int>? downloadedBytes,
    Expression<int>? totalBytes,
    Expression<int>? totalSegments,
    Expression<int>? completedSegments,
    Expression<String>? errorMessage,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (taskId != null) 'task_id': taskId,
      if (sourceId != null) 'source_id': sourceId,
      if (videoId != null) 'video_id': videoId,
      if (episodeId != null) 'episode_id': episodeId,
      if (title != null) 'title': title,
      if (episodeTitle != null) 'episode_title': episodeTitle,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (localPath != null) 'local_path': localPath,
      if (status != null) 'status': status,
      if (progress != null) 'progress': progress,
      if (downloadedBytes != null) 'downloaded_bytes': downloadedBytes,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (totalSegments != null) 'total_segments': totalSegments,
      if (completedSegments != null) 'completed_segments': completedSegments,
      if (errorMessage != null) 'error_message': errorMessage,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadRecordsCompanion copyWith({
    Value<String>? taskId,
    Value<String>? sourceId,
    Value<String>? videoId,
    Value<String>? episodeId,
    Value<String>? title,
    Value<String>? episodeTitle,
    Value<String?>? coverUrl,
    Value<String>? sourceUrl,
    Value<String?>? localPath,
    Value<String>? status,
    Value<double>? progress,
    Value<int>? downloadedBytes,
    Value<int>? totalBytes,
    Value<int>? totalSegments,
    Value<int>? completedSegments,
    Value<String?>? errorMessage,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return DownloadRecordsCompanion(
      taskId: taskId ?? this.taskId,
      sourceId: sourceId ?? this.sourceId,
      videoId: videoId ?? this.videoId,
      episodeId: episodeId ?? this.episodeId,
      title: title ?? this.title,
      episodeTitle: episodeTitle ?? this.episodeTitle,
      coverUrl: coverUrl ?? this.coverUrl,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      localPath: localPath ?? this.localPath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      totalSegments: totalSegments ?? this.totalSegments,
      completedSegments: completedSegments ?? this.completedSegments,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (videoId.present) {
      map['video_id'] = Variable<String>(videoId.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<String>(episodeId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (episodeTitle.present) {
      map['episode_title'] = Variable<String>(episodeTitle.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (progress.present) {
      map['progress'] = Variable<double>(progress.value);
    }
    if (downloadedBytes.present) {
      map['downloaded_bytes'] = Variable<int>(downloadedBytes.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (totalSegments.present) {
      map['total_segments'] = Variable<int>(totalSegments.value);
    }
    if (completedSegments.present) {
      map['completed_segments'] = Variable<int>(completedSegments.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRecordsCompanion(')
          ..write('taskId: $taskId, ')
          ..write('sourceId: $sourceId, ')
          ..write('videoId: $videoId, ')
          ..write('episodeId: $episodeId, ')
          ..write('title: $title, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('localPath: $localPath, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('downloadedBytes: $downloadedBytes, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('totalSegments: $totalSegments, ')
          ..write('completedSegments: $completedSegments, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SourceKvEntriesTable extends SourceKvEntries
    with TableInfo<$SourceKvEntriesTable, SourceKvEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SourceKvEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryKeyMeta = const VerificationMeta(
    'entryKey',
  );
  @override
  late final GeneratedColumn<String> entryKey = GeneratedColumn<String>(
    'entry_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryValueMeta = const VerificationMeta(
    'entryValue',
  );
  @override
  late final GeneratedColumn<String> entryValue = GeneratedColumn<String>(
    'entry_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    cacheKey,
    sourceId,
    entryKey,
    entryValue,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'source_kv_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SourceKvEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_key')) {
      context.handle(
        _entryKeyMeta,
        entryKey.isAcceptableOrUnknown(data['entry_key']!, _entryKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_entryKeyMeta);
    }
    if (data.containsKey('entry_value')) {
      context.handle(
        _entryValueMeta,
        entryValue.isAcceptableOrUnknown(data['entry_value']!, _entryValueMeta),
      );
    } else if (isInserting) {
      context.missing(_entryValueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  SourceKvEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SourceKvEntry(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_key'],
      )!,
      entryValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SourceKvEntriesTable createAlias(String alias) {
    return $SourceKvEntriesTable(attachedDatabase, alias);
  }
}

class SourceKvEntry extends DataClass implements Insertable<SourceKvEntry> {
  /// 复合主键（sourceId::key）。
  final String cacheKey;

  /// 源 ID。
  final String sourceId;

  /// 键名。
  final String entryKey;

  /// 值内容。
  final String entryValue;

  /// 更新时间。
  final DateTime updatedAt;
  const SourceKvEntry({
    required this.cacheKey,
    required this.sourceId,
    required this.entryKey,
    required this.entryValue,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['source_id'] = Variable<String>(sourceId);
    map['entry_key'] = Variable<String>(entryKey);
    map['entry_value'] = Variable<String>(entryValue);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SourceKvEntriesCompanion toCompanion(bool nullToAbsent) {
    return SourceKvEntriesCompanion(
      cacheKey: Value(cacheKey),
      sourceId: Value(sourceId),
      entryKey: Value(entryKey),
      entryValue: Value(entryValue),
      updatedAt: Value(updatedAt),
    );
  }

  factory SourceKvEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SourceKvEntry(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryKey: serializer.fromJson<String>(json['entryKey']),
      entryValue: serializer.fromJson<String>(json['entryValue']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'sourceId': serializer.toJson<String>(sourceId),
      'entryKey': serializer.toJson<String>(entryKey),
      'entryValue': serializer.toJson<String>(entryValue),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SourceKvEntry copyWith({
    String? cacheKey,
    String? sourceId,
    String? entryKey,
    String? entryValue,
    DateTime? updatedAt,
  }) => SourceKvEntry(
    cacheKey: cacheKey ?? this.cacheKey,
    sourceId: sourceId ?? this.sourceId,
    entryKey: entryKey ?? this.entryKey,
    entryValue: entryValue ?? this.entryValue,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SourceKvEntry copyWithCompanion(SourceKvEntriesCompanion data) {
    return SourceKvEntry(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryKey: data.entryKey.present ? data.entryKey.value : this.entryKey,
      entryValue: data.entryValue.present
          ? data.entryValue.value
          : this.entryValue,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SourceKvEntry(')
          ..write('cacheKey: $cacheKey, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryKey: $entryKey, ')
          ..write('entryValue: $entryValue, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(cacheKey, sourceId, entryKey, entryValue, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SourceKvEntry &&
          other.cacheKey == this.cacheKey &&
          other.sourceId == this.sourceId &&
          other.entryKey == this.entryKey &&
          other.entryValue == this.entryValue &&
          other.updatedAt == this.updatedAt);
}

class SourceKvEntriesCompanion extends UpdateCompanion<SourceKvEntry> {
  final Value<String> cacheKey;
  final Value<String> sourceId;
  final Value<String> entryKey;
  final Value<String> entryValue;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SourceKvEntriesCompanion({
    this.cacheKey = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.entryKey = const Value.absent(),
    this.entryValue = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SourceKvEntriesCompanion.insert({
    required String cacheKey,
    required String sourceId,
    required String entryKey,
    required String entryValue,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       sourceId = Value(sourceId),
       entryKey = Value(entryKey),
       entryValue = Value(entryValue),
       updatedAt = Value(updatedAt);
  static Insertable<SourceKvEntry> custom({
    Expression<String>? cacheKey,
    Expression<String>? sourceId,
    Expression<String>? entryKey,
    Expression<String>? entryValue,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (sourceId != null) 'source_id': sourceId,
      if (entryKey != null) 'entry_key': entryKey,
      if (entryValue != null) 'entry_value': entryValue,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SourceKvEntriesCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? sourceId,
    Value<String>? entryKey,
    Value<String>? entryValue,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SourceKvEntriesCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      sourceId: sourceId ?? this.sourceId,
      entryKey: entryKey ?? this.entryKey,
      entryValue: entryValue ?? this.entryValue,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryKey.present) {
      map['entry_key'] = Variable<String>(entryKey.value);
    }
    if (entryValue.present) {
      map['entry_value'] = Variable<String>(entryValue.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SourceKvEntriesCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryKey: $entryKey, ')
          ..write('entryValue: $entryValue, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SubscribedReposTable subscribedRepos = $SubscribedReposTable(
    this,
  );
  late final $InstalledSourcesTable installedSources = $InstalledSourcesTable(
    this,
  );
  late final $WatchHistoriesTable watchHistories = $WatchHistoriesTable(this);
  late final $FavoritesTable favorites = $FavoritesTable(this);
  late final $SearchHistoriesTable searchHistories = $SearchHistoriesTable(
    this,
  );
  late final $DownloadRecordsTable downloadRecords = $DownloadRecordsTable(
    this,
  );
  late final $SourceKvEntriesTable sourceKvEntries = $SourceKvEntriesTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    subscribedRepos,
    installedSources,
    watchHistories,
    favorites,
    searchHistories,
    downloadRecords,
    sourceKvEntries,
  ];
}

typedef $$SubscribedReposTableCreateCompanionBuilder =
    SubscribedReposCompanion Function({
      required String url,
      required String repoId,
      required String name,
      Value<String> description,
      Value<String> mirrorsJson,
      Value<int> sourceCount,
      Value<bool> enabled,
      required DateTime lastSyncedAt,
      Value<int> rowid,
    });
typedef $$SubscribedReposTableUpdateCompanionBuilder =
    SubscribedReposCompanion Function({
      Value<String> url,
      Value<String> repoId,
      Value<String> name,
      Value<String> description,
      Value<String> mirrorsJson,
      Value<int> sourceCount,
      Value<bool> enabled,
      Value<DateTime> lastSyncedAt,
      Value<int> rowid,
    });

class $$SubscribedReposTableFilterComposer
    extends Composer<_$AppDatabase, $SubscribedReposTable> {
  $$SubscribedReposTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repoId => $composableBuilder(
    column: $table.repoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mirrorsJson => $composableBuilder(
    column: $table.mirrorsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceCount => $composableBuilder(
    column: $table.sourceCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubscribedReposTableOrderingComposer
    extends Composer<_$AppDatabase, $SubscribedReposTable> {
  $$SubscribedReposTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repoId => $composableBuilder(
    column: $table.repoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mirrorsJson => $composableBuilder(
    column: $table.mirrorsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceCount => $composableBuilder(
    column: $table.sourceCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubscribedReposTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubscribedReposTable> {
  $$SubscribedReposTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get repoId =>
      $composableBuilder(column: $table.repoId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mirrorsJson => $composableBuilder(
    column: $table.mirrorsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sourceCount => $composableBuilder(
    column: $table.sourceCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );
}

class $$SubscribedReposTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubscribedReposTable,
          SubscribedRepo,
          $$SubscribedReposTableFilterComposer,
          $$SubscribedReposTableOrderingComposer,
          $$SubscribedReposTableAnnotationComposer,
          $$SubscribedReposTableCreateCompanionBuilder,
          $$SubscribedReposTableUpdateCompanionBuilder,
          (
            SubscribedRepo,
            BaseReferences<
              _$AppDatabase,
              $SubscribedReposTable,
              SubscribedRepo
            >,
          ),
          SubscribedRepo,
          PrefetchHooks Function()
        > {
  $$SubscribedReposTableTableManager(
    _$AppDatabase db,
    $SubscribedReposTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubscribedReposTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubscribedReposTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubscribedReposTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<String> repoId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> mirrorsJson = const Value.absent(),
                Value<int> sourceCount = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscribedReposCompanion(
                url: url,
                repoId: repoId,
                name: name,
                description: description,
                mirrorsJson: mirrorsJson,
                sourceCount: sourceCount,
                enabled: enabled,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                required String repoId,
                required String name,
                Value<String> description = const Value.absent(),
                Value<String> mirrorsJson = const Value.absent(),
                Value<int> sourceCount = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required DateTime lastSyncedAt,
                Value<int> rowid = const Value.absent(),
              }) => SubscribedReposCompanion.insert(
                url: url,
                repoId: repoId,
                name: name,
                description: description,
                mirrorsJson: mirrorsJson,
                sourceCount: sourceCount,
                enabled: enabled,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubscribedReposTable, SubscribedRepo>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SubscribedReposTable,
                    SubscribedRepo
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SubscribedReposTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubscribedReposTable,
      SubscribedRepo,
      $$SubscribedReposTableFilterComposer,
      $$SubscribedReposTableOrderingComposer,
      $$SubscribedReposTableAnnotationComposer,
      $$SubscribedReposTableCreateCompanionBuilder,
      $$SubscribedReposTableUpdateCompanionBuilder,
      (
        SubscribedRepo,
        BaseReferences<_$AppDatabase, $SubscribedReposTable, SubscribedRepo>,
      ),
      SubscribedRepo,
      PrefetchHooks Function()
    >;
typedef $$InstalledSourcesTableCreateCompanionBuilder =
    InstalledSourcesCompanion Function({
      required String id,
      required String name,
      required String version,
      required String engineType,
      required String manifestJson,
      Value<String?> repoUrl,
      Value<String?> sha256,
      Value<bool> enabled,
      Value<bool> isHidden,
      Value<int> sortOrder,
      required DateTime installedAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$InstalledSourcesTableUpdateCompanionBuilder =
    InstalledSourcesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> version,
      Value<String> engineType,
      Value<String> manifestJson,
      Value<String?> repoUrl,
      Value<String?> sha256,
      Value<bool> enabled,
      Value<bool> isHidden,
      Value<int> sortOrder,
      Value<DateTime> installedAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$InstalledSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $InstalledSourcesTable> {
  $$InstalledSourcesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get engineType => $composableBuilder(
    column: $table.engineType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repoUrl => $composableBuilder(
    column: $table.repoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InstalledSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $InstalledSourcesTable> {
  $$InstalledSourcesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get engineType => $composableBuilder(
    column: $table.engineType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repoUrl => $composableBuilder(
    column: $table.repoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InstalledSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $InstalledSourcesTable> {
  $$InstalledSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get engineType => $composableBuilder(
    column: $table.engineType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repoUrl =>
      $composableBuilder(column: $table.repoUrl, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get isHidden =>
      $composableBuilder(column: $table.isHidden, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$InstalledSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InstalledSourcesTable,
          InstalledSource,
          $$InstalledSourcesTableFilterComposer,
          $$InstalledSourcesTableOrderingComposer,
          $$InstalledSourcesTableAnnotationComposer,
          $$InstalledSourcesTableCreateCompanionBuilder,
          $$InstalledSourcesTableUpdateCompanionBuilder,
          (
            InstalledSource,
            BaseReferences<
              _$AppDatabase,
              $InstalledSourcesTable,
              InstalledSource
            >,
          ),
          InstalledSource,
          PrefetchHooks Function()
        > {
  $$InstalledSourcesTableTableManager(
    _$AppDatabase db,
    $InstalledSourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InstalledSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InstalledSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InstalledSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> version = const Value.absent(),
                Value<String> engineType = const Value.absent(),
                Value<String> manifestJson = const Value.absent(),
                Value<String?> repoUrl = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> installedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InstalledSourcesCompanion(
                id: id,
                name: name,
                version: version,
                engineType: engineType,
                manifestJson: manifestJson,
                repoUrl: repoUrl,
                sha256: sha256,
                enabled: enabled,
                isHidden: isHidden,
                sortOrder: sortOrder,
                installedAt: installedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String version,
                required String engineType,
                required String manifestJson,
                Value<String?> repoUrl = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required DateTime installedAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => InstalledSourcesCompanion.insert(
                id: id,
                name: name,
                version: version,
                engineType: engineType,
                manifestJson: manifestJson,
                repoUrl: repoUrl,
                sha256: sha256,
                enabled: enabled,
                isHidden: isHidden,
                sortOrder: sortOrder,
                installedAt: installedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InstalledSourcesTable, InstalledSource>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $InstalledSourcesTable,
                    InstalledSource
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InstalledSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InstalledSourcesTable,
      InstalledSource,
      $$InstalledSourcesTableFilterComposer,
      $$InstalledSourcesTableOrderingComposer,
      $$InstalledSourcesTableAnnotationComposer,
      $$InstalledSourcesTableCreateCompanionBuilder,
      $$InstalledSourcesTableUpdateCompanionBuilder,
      (
        InstalledSource,
        BaseReferences<_$AppDatabase, $InstalledSourcesTable, InstalledSource>,
      ),
      InstalledSource,
      PrefetchHooks Function()
    >;
typedef $$WatchHistoriesTableCreateCompanionBuilder =
    WatchHistoriesCompanion Function({
      required String id,
      required String sourceId,
      required String videoId,
      required String title,
      Value<String?> coverUrl,
      Value<String> episodeId,
      Value<String> episodeTitle,
      Value<int> routeIndex,
      Value<int> positionMs,
      Value<int> durationMs,
      Value<bool> isShortVideo,
      Value<String> extraJson,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$WatchHistoriesTableUpdateCompanionBuilder =
    WatchHistoriesCompanion Function({
      Value<String> id,
      Value<String> sourceId,
      Value<String> videoId,
      Value<String> title,
      Value<String?> coverUrl,
      Value<String> episodeId,
      Value<String> episodeTitle,
      Value<int> routeIndex,
      Value<int> positionMs,
      Value<int> durationMs,
      Value<bool> isShortVideo,
      Value<String> extraJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$WatchHistoriesTableFilterComposer
    extends Composer<_$AppDatabase, $WatchHistoriesTable> {
  $$WatchHistoriesTableFilterComposer({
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

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get routeIndex => $composableBuilder(
    column: $table.routeIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extraJson => $composableBuilder(
    column: $table.extraJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WatchHistoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $WatchHistoriesTable> {
  $$WatchHistoriesTableOrderingComposer({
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

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get routeIndex => $composableBuilder(
    column: $table.routeIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extraJson => $composableBuilder(
    column: $table.extraJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WatchHistoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WatchHistoriesTable> {
  $$WatchHistoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get videoId =>
      $composableBuilder(column: $table.videoId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get routeIndex => $composableBuilder(
    column: $table.routeIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extraJson =>
      $composableBuilder(column: $table.extraJson, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$WatchHistoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WatchHistoriesTable,
          WatchHistory,
          $$WatchHistoriesTableFilterComposer,
          $$WatchHistoriesTableOrderingComposer,
          $$WatchHistoriesTableAnnotationComposer,
          $$WatchHistoriesTableCreateCompanionBuilder,
          $$WatchHistoriesTableUpdateCompanionBuilder,
          (
            WatchHistory,
            BaseReferences<_$AppDatabase, $WatchHistoriesTable, WatchHistory>,
          ),
          WatchHistory,
          PrefetchHooks Function()
        > {
  $$WatchHistoriesTableTableManager(
    _$AppDatabase db,
    $WatchHistoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WatchHistoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WatchHistoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WatchHistoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> videoId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<String> episodeTitle = const Value.absent(),
                Value<int> routeIndex = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isShortVideo = const Value.absent(),
                Value<String> extraJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WatchHistoriesCompanion(
                id: id,
                sourceId: sourceId,
                videoId: videoId,
                title: title,
                coverUrl: coverUrl,
                episodeId: episodeId,
                episodeTitle: episodeTitle,
                routeIndex: routeIndex,
                positionMs: positionMs,
                durationMs: durationMs,
                isShortVideo: isShortVideo,
                extraJson: extraJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                required String videoId,
                required String title,
                Value<String?> coverUrl = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<String> episodeTitle = const Value.absent(),
                Value<int> routeIndex = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isShortVideo = const Value.absent(),
                Value<String> extraJson = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => WatchHistoriesCompanion.insert(
                id: id,
                sourceId: sourceId,
                videoId: videoId,
                title: title,
                coverUrl: coverUrl,
                episodeId: episodeId,
                episodeTitle: episodeTitle,
                routeIndex: routeIndex,
                positionMs: positionMs,
                durationMs: durationMs,
                isShortVideo: isShortVideo,
                extraJson: extraJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WatchHistoriesTable, WatchHistory>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WatchHistoriesTable,
                    WatchHistory
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WatchHistoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WatchHistoriesTable,
      WatchHistory,
      $$WatchHistoriesTableFilterComposer,
      $$WatchHistoriesTableOrderingComposer,
      $$WatchHistoriesTableAnnotationComposer,
      $$WatchHistoriesTableCreateCompanionBuilder,
      $$WatchHistoriesTableUpdateCompanionBuilder,
      (
        WatchHistory,
        BaseReferences<_$AppDatabase, $WatchHistoriesTable, WatchHistory>,
      ),
      WatchHistory,
      PrefetchHooks Function()
    >;
typedef $$FavoritesTableCreateCompanionBuilder = FavoritesCompanion Function({
  required String id,
  required String sourceId,
  required String videoId,
  required String title,
  Value<String?> coverUrl,
  Value<String?> subtitle,
  Value<String?> score,
  Value<bool> isShortVideo,
  Value<bool> pinned,
  Value<String> extraJson,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$FavoritesTableUpdateCompanionBuilder = FavoritesCompanion Function({
  Value<String> id,
  Value<String> sourceId,
  Value<String> videoId,
  Value<String> title,
  Value<String?> coverUrl,
  Value<String?> subtitle,
  Value<String?> score,
  Value<bool> isShortVideo,
  Value<bool> pinned,
  Value<String> extraJson,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$FavoritesTableFilterComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableFilterComposer({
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

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extraJson => $composableBuilder(
    column: $table.extraJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoritesTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableOrderingComposer({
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

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extraJson => $composableBuilder(
    column: $table.extraJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoritesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get videoId =>
      $composableBuilder(column: $table.videoId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<bool> get isShortVideo => $composableBuilder(
    column: $table.isShortVideo,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<String> get extraJson =>
      $composableBuilder(column: $table.extraJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$FavoritesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoritesTable,
          Favorite,
          $$FavoritesTableFilterComposer,
          $$FavoritesTableOrderingComposer,
          $$FavoritesTableAnnotationComposer,
          $$FavoritesTableCreateCompanionBuilder,
          $$FavoritesTableUpdateCompanionBuilder,
          (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
          Favorite,
          PrefetchHooks Function()
        > {
  $$FavoritesTableTableManager(_$AppDatabase db, $FavoritesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> videoId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> subtitle = const Value.absent(),
                Value<String?> score = const Value.absent(),
                Value<bool> isShortVideo = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<String> extraJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion(
                id: id,
                sourceId: sourceId,
                videoId: videoId,
                title: title,
                coverUrl: coverUrl,
                subtitle: subtitle,
                score: score,
                isShortVideo: isShortVideo,
                pinned: pinned,
                extraJson: extraJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                required String videoId,
                required String title,
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> subtitle = const Value.absent(),
                Value<String?> score = const Value.absent(),
                Value<bool> isShortVideo = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<String> extraJson = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion.insert(
                id: id,
                sourceId: sourceId,
                videoId: videoId,
                title: title,
                coverUrl: coverUrl,
                subtitle: subtitle,
                score: score,
                isShortVideo: isShortVideo,
                pinned: pinned,
                extraJson: extraJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavoritesTable, Favorite>(table),
                  BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoritesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoritesTable,
      Favorite,
      $$FavoritesTableFilterComposer,
      $$FavoritesTableOrderingComposer,
      $$FavoritesTableAnnotationComposer,
      $$FavoritesTableCreateCompanionBuilder,
      $$FavoritesTableUpdateCompanionBuilder,
      (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
      Favorite,
      PrefetchHooks Function()
    >;
typedef $$SearchHistoriesTableCreateCompanionBuilder =
    SearchHistoriesCompanion Function({
      required String keyword,
      required DateTime searchedAt,
      Value<int> rowid,
    });
typedef $$SearchHistoriesTableUpdateCompanionBuilder =
    SearchHistoriesCompanion Function({
      Value<String> keyword,
      Value<DateTime> searchedAt,
      Value<int> rowid,
    });

class $$SearchHistoriesTableFilterComposer
    extends Composer<_$AppDatabase, $SearchHistoriesTable> {
  $$SearchHistoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get keyword => $composableBuilder(
    column: $table.keyword,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get searchedAt => $composableBuilder(
    column: $table.searchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SearchHistoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SearchHistoriesTable> {
  $$SearchHistoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get keyword => $composableBuilder(
    column: $table.keyword,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get searchedAt => $composableBuilder(
    column: $table.searchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SearchHistoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SearchHistoriesTable> {
  $$SearchHistoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get keyword =>
      $composableBuilder(column: $table.keyword, builder: (column) => column);

  GeneratedColumn<DateTime> get searchedAt => $composableBuilder(
    column: $table.searchedAt,
    builder: (column) => column,
  );
}

class $$SearchHistoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SearchHistoriesTable,
          SearchHistory,
          $$SearchHistoriesTableFilterComposer,
          $$SearchHistoriesTableOrderingComposer,
          $$SearchHistoriesTableAnnotationComposer,
          $$SearchHistoriesTableCreateCompanionBuilder,
          $$SearchHistoriesTableUpdateCompanionBuilder,
          (
            SearchHistory,
            BaseReferences<_$AppDatabase, $SearchHistoriesTable, SearchHistory>,
          ),
          SearchHistory,
          PrefetchHooks Function()
        > {
  $$SearchHistoriesTableTableManager(
    _$AppDatabase db,
    $SearchHistoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SearchHistoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SearchHistoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SearchHistoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> keyword = const Value.absent(),
                Value<DateTime> searchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchHistoriesCompanion(
                keyword: keyword,
                searchedAt: searchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String keyword,
                required DateTime searchedAt,
                Value<int> rowid = const Value.absent(),
              }) => SearchHistoriesCompanion.insert(
                keyword: keyword,
                searchedAt: searchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SearchHistoriesTable, SearchHistory>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SearchHistoriesTable,
                    SearchHistory
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SearchHistoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SearchHistoriesTable,
      SearchHistory,
      $$SearchHistoriesTableFilterComposer,
      $$SearchHistoriesTableOrderingComposer,
      $$SearchHistoriesTableAnnotationComposer,
      $$SearchHistoriesTableCreateCompanionBuilder,
      $$SearchHistoriesTableUpdateCompanionBuilder,
      (
        SearchHistory,
        BaseReferences<_$AppDatabase, $SearchHistoriesTable, SearchHistory>,
      ),
      SearchHistory,
      PrefetchHooks Function()
    >;
typedef $$DownloadRecordsTableCreateCompanionBuilder =
    DownloadRecordsCompanion Function({
      required String taskId,
      required String sourceId,
      required String videoId,
      Value<String> episodeId,
      required String title,
      Value<String> episodeTitle,
      Value<String?> coverUrl,
      required String sourceUrl,
      Value<String?> localPath,
      required String status,
      Value<double> progress,
      Value<int> downloadedBytes,
      Value<int> totalBytes,
      Value<int> totalSegments,
      Value<int> completedSegments,
      Value<String?> errorMessage,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$DownloadRecordsTableUpdateCompanionBuilder =
    DownloadRecordsCompanion Function({
      Value<String> taskId,
      Value<String> sourceId,
      Value<String> videoId,
      Value<String> episodeId,
      Value<String> title,
      Value<String> episodeTitle,
      Value<String?> coverUrl,
      Value<String> sourceUrl,
      Value<String?> localPath,
      Value<String> status,
      Value<double> progress,
      Value<int> downloadedBytes,
      Value<int> totalBytes,
      Value<int> totalSegments,
      Value<int> completedSegments,
      Value<String?> errorMessage,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$DownloadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalSegments => $composableBuilder(
    column: $table.totalSegments,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedSegments => $composableBuilder(
    column: $table.completedSegments,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalSegments => $composableBuilder(
    column: $table.totalSegments,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedSegments => $composableBuilder(
    column: $table.completedSegments,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadRecordsTable> {
  $$DownloadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get videoId =>
      $composableBuilder(column: $table.videoId, builder: (column) => column);

  GeneratedColumn<String> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get downloadedBytes => $composableBuilder(
    column: $table.downloadedBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalSegments => $composableBuilder(
    column: $table.totalSegments,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedSegments => $composableBuilder(
    column: $table.completedSegments,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DownloadRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadRecordsTable,
          DownloadRecord,
          $$DownloadRecordsTableFilterComposer,
          $$DownloadRecordsTableOrderingComposer,
          $$DownloadRecordsTableAnnotationComposer,
          $$DownloadRecordsTableCreateCompanionBuilder,
          $$DownloadRecordsTableUpdateCompanionBuilder,
          (
            DownloadRecord,
            BaseReferences<
              _$AppDatabase,
              $DownloadRecordsTable,
              DownloadRecord
            >,
          ),
          DownloadRecord,
          PrefetchHooks Function()
        > {
  $$DownloadRecordsTableTableManager(
    _$AppDatabase db,
    $DownloadRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> taskId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> videoId = const Value.absent(),
                Value<String> episodeId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> episodeTitle = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String> sourceUrl = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<int> downloadedBytes = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> totalSegments = const Value.absent(),
                Value<int> completedSegments = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadRecordsCompanion(
                taskId: taskId,
                sourceId: sourceId,
                videoId: videoId,
                episodeId: episodeId,
                title: title,
                episodeTitle: episodeTitle,
                coverUrl: coverUrl,
                sourceUrl: sourceUrl,
                localPath: localPath,
                status: status,
                progress: progress,
                downloadedBytes: downloadedBytes,
                totalBytes: totalBytes,
                totalSegments: totalSegments,
                completedSegments: completedSegments,
                errorMessage: errorMessage,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String taskId,
                required String sourceId,
                required String videoId,
                Value<String> episodeId = const Value.absent(),
                required String title,
                Value<String> episodeTitle = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                required String sourceUrl,
                Value<String?> localPath = const Value.absent(),
                required String status,
                Value<double> progress = const Value.absent(),
                Value<int> downloadedBytes = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> totalSegments = const Value.absent(),
                Value<int> completedSegments = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DownloadRecordsCompanion.insert(
                taskId: taskId,
                sourceId: sourceId,
                videoId: videoId,
                episodeId: episodeId,
                title: title,
                episodeTitle: episodeTitle,
                coverUrl: coverUrl,
                sourceUrl: sourceUrl,
                localPath: localPath,
                status: status,
                progress: progress,
                downloadedBytes: downloadedBytes,
                totalBytes: totalBytes,
                totalSegments: totalSegments,
                completedSegments: completedSegments,
                errorMessage: errorMessage,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadRecordsTable, DownloadRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DownloadRecordsTable,
                    DownloadRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadRecordsTable,
      DownloadRecord,
      $$DownloadRecordsTableFilterComposer,
      $$DownloadRecordsTableOrderingComposer,
      $$DownloadRecordsTableAnnotationComposer,
      $$DownloadRecordsTableCreateCompanionBuilder,
      $$DownloadRecordsTableUpdateCompanionBuilder,
      (
        DownloadRecord,
        BaseReferences<_$AppDatabase, $DownloadRecordsTable, DownloadRecord>,
      ),
      DownloadRecord,
      PrefetchHooks Function()
    >;
typedef $$SourceKvEntriesTableCreateCompanionBuilder =
    SourceKvEntriesCompanion Function({
      required String cacheKey,
      required String sourceId,
      required String entryKey,
      required String entryValue,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SourceKvEntriesTableUpdateCompanionBuilder =
    SourceKvEntriesCompanion Function({
      Value<String> cacheKey,
      Value<String> sourceId,
      Value<String> entryKey,
      Value<String> entryValue,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SourceKvEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $SourceKvEntriesTable> {
  $$SourceKvEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryKey => $composableBuilder(
    column: $table.entryKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryValue => $composableBuilder(
    column: $table.entryValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SourceKvEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SourceKvEntriesTable> {
  $$SourceKvEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryKey => $composableBuilder(
    column: $table.entryKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryValue => $composableBuilder(
    column: $table.entryValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SourceKvEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SourceKvEntriesTable> {
  $$SourceKvEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryKey =>
      $composableBuilder(column: $table.entryKey, builder: (column) => column);

  GeneratedColumn<String> get entryValue => $composableBuilder(
    column: $table.entryValue,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SourceKvEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SourceKvEntriesTable,
          SourceKvEntry,
          $$SourceKvEntriesTableFilterComposer,
          $$SourceKvEntriesTableOrderingComposer,
          $$SourceKvEntriesTableAnnotationComposer,
          $$SourceKvEntriesTableCreateCompanionBuilder,
          $$SourceKvEntriesTableUpdateCompanionBuilder,
          (
            SourceKvEntry,
            BaseReferences<_$AppDatabase, $SourceKvEntriesTable, SourceKvEntry>,
          ),
          SourceKvEntry,
          PrefetchHooks Function()
        > {
  $$SourceKvEntriesTableTableManager(
    _$AppDatabase db,
    $SourceKvEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SourceKvEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SourceKvEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SourceKvEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> entryKey = const Value.absent(),
                Value<String> entryValue = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SourceKvEntriesCompanion(
                cacheKey: cacheKey,
                sourceId: sourceId,
                entryKey: entryKey,
                entryValue: entryValue,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String sourceId,
                required String entryKey,
                required String entryValue,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SourceKvEntriesCompanion.insert(
                cacheKey: cacheKey,
                sourceId: sourceId,
                entryKey: entryKey,
                entryValue: entryValue,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SourceKvEntriesTable, SourceKvEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SourceKvEntriesTable,
                    SourceKvEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SourceKvEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SourceKvEntriesTable,
      SourceKvEntry,
      $$SourceKvEntriesTableFilterComposer,
      $$SourceKvEntriesTableOrderingComposer,
      $$SourceKvEntriesTableAnnotationComposer,
      $$SourceKvEntriesTableCreateCompanionBuilder,
      $$SourceKvEntriesTableUpdateCompanionBuilder,
      (
        SourceKvEntry,
        BaseReferences<_$AppDatabase, $SourceKvEntriesTable, SourceKvEntry>,
      ),
      SourceKvEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SubscribedReposTableTableManager get subscribedRepos =>
      $$SubscribedReposTableTableManager(_db, _db.subscribedRepos);
  $$InstalledSourcesTableTableManager get installedSources =>
      $$InstalledSourcesTableTableManager(_db, _db.installedSources);
  $$WatchHistoriesTableTableManager get watchHistories =>
      $$WatchHistoriesTableTableManager(_db, _db.watchHistories);
  $$FavoritesTableTableManager get favorites =>
      $$FavoritesTableTableManager(_db, _db.favorites);
  $$SearchHistoriesTableTableManager get searchHistories =>
      $$SearchHistoriesTableTableManager(_db, _db.searchHistories);
  $$DownloadRecordsTableTableManager get downloadRecords =>
      $$DownloadRecordsTableTableManager(_db, _db.downloadRecords);
  $$SourceKvEntriesTableTableManager get sourceKvEntries =>
      $$SourceKvEntriesTableTableManager(_db, _db.sourceKvEntries);
}
