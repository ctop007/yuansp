import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// 已订阅的 GitHub 源仓库表。
class SubscribedRepos extends Table {
  /// 仓库索引 URL（主键）。
  TextColumn get url => text()();

  /// 仓库标识 ID。
  TextColumn get repoId => text()();

  /// 仓库名称。
  TextColumn get name => text()();

  /// 仓库说明。
  TextColumn get description => text().withDefault(const Constant(''))();

  /// 镜像前缀列表 JSON。
  TextColumn get mirrorsJson => text().withDefault(const Constant('[]'))();

  /// 收录的源数量。
  IntColumn get sourceCount => integer().withDefault(const Constant(0))();

  /// 是否启用。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// 最近一次同步时间。
  DateTimeColumn get lastSyncedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {url};
}

/// 已安装的本地/远程视频源表。
class InstalledSources extends Table {
  /// 源唯一 ID（主键）。
  TextColumn get id => text()();

  /// 源名称。
  TextColumn get name => text()();

  /// SemVer 版本号。
  TextColumn get version => text()();

  /// 引擎类型字符串（catalog / cms / rule / js / legacyJsV1）。
  TextColumn get engineType => text()();

  /// 完整 SourceManifest JSON 序列化内容。
  TextColumn get manifestJson => text()();

  /// 所属订阅仓库地址（本地导入为空）。
  TextColumn get repoUrl => text().nullable()();

  /// 内容 SHA-256 摘要。
  TextColumn get sha256 => text().nullable()();

  /// 是否启用该源（用于首页及聚合搜索过滤）。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// 是否隐藏为私密模块（长按首页 Logo 才可临时可见）。
  BoolColumn get isHidden => boolean().withDefault(const Constant(false))();

  /// 自定义排序权值。
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// 首次安装时间。
  DateTimeColumn get installedAt => dateTime()();

  /// 最近更新时间。
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 观看历史与断点续播记录表。
class WatchHistories extends Table {
  /// 复合主键（sourceId::videoId）。
  TextColumn get id => text()();

  /// 所属源 ID。
  TextColumn get sourceId => text()();

  /// 影片 ID。
  TextColumn get videoId => text()();

  /// 影片标题。
  TextColumn get title => text()();

  /// 封面地址。
  TextColumn get coverUrl => text().nullable()();

  /// 上次观看的剧集 ID。
  TextColumn get episodeId => text().withDefault(const Constant(''))();

  /// 上次观看的剧集名称。
  TextColumn get episodeTitle => text().withDefault(const Constant(''))();

  /// 上次选中的播放线路索引。
  IntColumn get routeIndex => integer().withDefault(const Constant(0))();

  /// 已播放毫秒数。
  IntColumn get positionMs => integer().withDefault(const Constant(0))();

  /// 影片总毫秒数。
  IntColumn get durationMs => integer().withDefault(const Constant(0))();

  /// 是否为短视频流。
  BoolColumn get isShortVideo => boolean().withDefault(const Constant(false))();

  /// 附加卡片 JSON（用于历史列表快速重建详情入口）。
  TextColumn get extraJson => text().withDefault(const Constant('{}'))();

  /// 最近播放时间戳。
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 收藏/追剧书架表。
class Favorites extends Table {
  /// 复合主键（sourceId::videoId）。
  TextColumn get id => text()();

  /// 所属源 ID。
  TextColumn get sourceId => text()();

  /// 影片 ID。
  TextColumn get videoId => text()();

  /// 影片标题。
  TextColumn get title => text()();

  /// 封面地址。
  TextColumn get coverUrl => text().nullable()();

  /// 副标题或更新备注。
  TextColumn get subtitle => text().nullable()();

  /// 评分文本。
  TextColumn get score => text().nullable()();

  /// 是否短视频。
  BoolColumn get isShortVideo => boolean().withDefault(const Constant(false))();

  /// 是否置顶。
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();

  /// 完整 MediaItem 序列化 JSON。
  TextColumn get extraJson => text().withDefault(const Constant('{}'))();

  /// 收藏时间。
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 搜索历史表。
class SearchHistories extends Table {
  /// 搜索关键词（主键）。
  TextColumn get keyword => text()();

  /// 搜索时间。
  DateTimeColumn get searchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {keyword};
}

/// 离线下载记录表。
class DownloadRecords extends Table {
  /// 任务唯一 ID。
  TextColumn get taskId => text()();

  /// 所属源 ID。
  TextColumn get sourceId => text()();

  /// 视频 ID。
  TextColumn get videoId => text()();

  /// 剧集 ID。
  TextColumn get episodeId => text().withDefault(const Constant(''))();

  /// 影片标题。
  TextColumn get title => text()();

  /// 剧集名称。
  TextColumn get episodeTitle => text().withDefault(const Constant(''))();

  /// 封面地址。
  TextColumn get coverUrl => text().nullable()();

  /// 原始流地址。
  TextColumn get sourceUrl => text()();

  /// 本地已完成媒体文件入口路径。
  TextColumn get localPath => text().nullable()();

  /// 任务状态字符串。
  TextColumn get status => text()();

  /// 进度（0.0 ~ 1.0）。
  RealColumn get progress => real().withDefault(const Constant(0.0))();

  /// 已下载字节数。
  IntColumn get downloadedBytes => integer().withDefault(const Constant(0))();

  /// 总字节数。
  IntColumn get totalBytes => integer().withDefault(const Constant(0))();

  /// HLS 总分片数。
  IntColumn get totalSegments => integer().withDefault(const Constant(0))();

  /// HLS 已完成分片数。
  IntColumn get completedSegments => integer().withDefault(const Constant(0))();

  /// 错误描述。
  TextColumn get errorMessage => text().nullable()();

  /// 创建时间。
  DateTimeColumn get createdAt => dateTime()();

  /// 更新时间。
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {taskId};
}

/// 按 sourceId 严格隔离的源脚本键值存储表。
class SourceKvEntries extends Table {
  /// 复合主键（sourceId::key）。
  TextColumn get cacheKey => text()();

  /// 源 ID。
  TextColumn get sourceId => text()();

  /// 键名。
  TextColumn get entryKey => text()();

  /// 值内容。
  TextColumn get entryValue => text()();

  /// 更新时间。
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

/// 猿视频全平台本地 SQLite 数据库（基于 Drift）。
@DriftDatabase(
  tables: [
    SubscribedRepos,
    InstalledSources,
    WatchHistories,
    Favorites,
    SearchHistories,
    DownloadRecords,
    SourceKvEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// 专用于单元测试的内存或自定义数据库构造函数。
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'yuansp_261206');
  }

  // ==================== 订阅仓库操作 ====================

  /// 监听全部订阅仓库。
  Stream<List<SubscribedRepo>> watchSubscribedRepos() {
    return (select(subscribedRepos)
          ..orderBy([(t) => OrderingTerm.desc(t.lastSyncedAt)]))
        .watch();
  }

  /// 新增或更新仓库订阅记录。
  Future<void> upsertSubscribedRepo(SubscribedReposCompanion entry) {
    return into(subscribedRepos).insertOnConflictUpdate(entry);
  }

  /// 删除订阅仓库。
  Future<int> deleteSubscribedRepo(String url) {
    return (delete(subscribedRepos)..where((t) => t.url.equals(url))).go();
  }

  // ==================== 已安装源操作 ====================

  /// 监听全部已安装源。
  Stream<List<InstalledSource>> watchInstalledSources() {
    return (select(installedSources)..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.desc(t.updatedAt),
        ]))
        .watch();
  }

  /// 查询全部已安装源一次性快照。
  Future<List<InstalledSource>> getAllInstalledSources() {
    return (select(installedSources)..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.desc(t.updatedAt),
        ]))
        .get();
  }

  /// 插入或更新单个视频源。
  Future<void> upsertInstalledSource(InstalledSourcesCompanion entry) {
    return into(installedSources).insertOnConflictUpdate(entry);
  }

  /// 切换视频源启用状态。
  Future<void> setSourceEnabled(String id, bool enabled) {
    return (update(installedSources)..where((t) => t.id.equals(id))).write(
      InstalledSourcesCompanion(
        enabled: Value(enabled),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// 切换视频源隐藏状态。
  Future<void> setSourceHidden(String id, bool isHidden) {
    return (update(installedSources)..where((t) => t.id.equals(id))).write(
      InstalledSourcesCompanion(
        isHidden: Value(isHidden),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// 删除已安装的视频源（同步清理其隔离 KV）。
  Future<void> deleteInstalledSource(String id) async {
    await transaction(() async {
      await (delete(installedSources)..where((t) => t.id.equals(id))).go();
      await (delete(sourceKvEntries)..where((t) => t.sourceId.equals(id))).go();
    });
  }

  // ==================== 观看历史与断点续播 ====================

  /// 监听观看历史（按最近播放时间倒序）。
  Stream<List<WatchHistory>> watchHistoriesStream() {
    return (select(watchHistories)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  /// 查询某部影片的断点续播记录。
  Future<WatchHistory?> getWatchHistory(String sourceId, String videoId) {
    final key = '$sourceId::$videoId';
    return (select(watchHistories)..where((t) => t.id.equals(key)))
        .getSingleOrNull();
  }

  /// 保存或刷新观看进度。
  Future<void> upsertWatchHistory(WatchHistoriesCompanion entry) {
    return into(watchHistories).insertOnConflictUpdate(entry);
  }

  /// 删除单条观看历史。
  Future<int> deleteWatchHistory(String id) {
    return (delete(watchHistories)..where((t) => t.id.equals(id))).go();
  }

  /// 清空全部观看历史。
  Future<int> clearWatchHistories() => delete(watchHistories).go();

  // ==================== 收藏书架 ====================

  /// 监听收藏列表（置顶优先，按时间倒序）。
  Stream<List<Favorite>> watchFavoritesStream() {
    return (select(favorites)..orderBy([
          (t) => OrderingTerm.desc(t.pinned),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .watch();
  }

  /// 监听单部影片是否已收藏。
  Stream<bool> watchIsFavorite(String sourceId, String videoId) {
    final key = '$sourceId::$videoId';
    return (select(favorites)..where((t) => t.id.equals(key)))
        .watchSingleOrNull()
        .map((row) => row != null);
  }

  /// 切换收藏状态。
  Future<bool> toggleFavorite(FavoritesCompanion entry) async {
    final id = entry.id.value;
    final existing = await (select(favorites)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (existing != null) {
      await (delete(favorites)..where((t) => t.id.equals(id))).go();
      return false;
    } else {
      await into(favorites).insert(entry);
      return true;
    }
  }

  /// 切换收藏置顶状态。
  Future<void> setFavoritePinned(String id, bool pinned) {
    return (update(favorites)..where((t) => t.id.equals(id))).write(
      FavoritesCompanion(pinned: Value(pinned)),
    );
  }

  /// 移除收藏。
  Future<int> removeFavorite(String id) {
    return (delete(favorites)..where((t) => t.id.equals(id))).go();
  }

  // ==================== 搜索历史 ====================

  /// 监听搜索历史（最近搜索优先）。
  Stream<List<SearchHistory>> watchSearchHistories({int limit = 30}) {
    return (select(searchHistories)
          ..orderBy([(t) => OrderingTerm.desc(t.searchedAt)])
          ..limit(limit))
        .watch();
  }

  /// 记录一条搜索关键词。
  Future<void> addSearchKeyword(String keyword) {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return Future.value();
    return into(searchHistories).insertOnConflictUpdate(
      SearchHistoriesCompanion(
        keyword: Value(trimmed),
        searchedAt: Value(DateTime.now()),
      ),
    );
  }

  /// 删除单条搜索关键词。
  Future<int> deleteSearchKeyword(String keyword) {
    return (delete(searchHistories)..where((t) => t.keyword.equals(keyword)))
        .go();
  }

  /// 清空全部搜索历史。
  Future<int> clearSearchHistories() => delete(searchHistories).go();

  // ==================== 源隔离 KV 缓存 ====================

  /// 读取源专属 KV 键值。
  Future<String?> readSourceKv(String sourceId, String key) async {
    final composite = '$sourceId::$key';
    final row = await (select(sourceKvEntries)
          ..where((t) => t.cacheKey.equals(composite)))
        .getSingleOrNull();
    return row?.entryValue;
  }

  /// 写入源专属 KV 键值。
  Future<void> writeSourceKv(String sourceId, String key, String value) {
    final composite = '$sourceId::$key';
    return into(sourceKvEntries).insertOnConflictUpdate(
      SourceKvEntriesCompanion(
        cacheKey: Value(composite),
        sourceId: Value(sourceId),
        entryKey: Value(key),
        entryValue: Value(value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// 清理单个源的所有 KV 缓存。
  Future<int> clearSourceKv(String sourceId) {
    return (delete(sourceKvEntries)..where((t) => t.sourceId.equals(sourceId)))
        .go();
  }

  // ==================== 下载记录持久化 ====================

  ///  读取所有下载任务记录。
  Future<List<DownloadRecord>> getAllDownloadRecords() {
    return (select(downloadRecords)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  /// 插入或更新一条下载记录。
  Future<void> upsertDownloadRecord(DownloadRecordsCompanion entry) {
    return into(downloadRecords).insertOnConflictUpdate(entry);
  }

  /// 删除一条下载记录。
  Future<int> deleteDownloadRecord(String taskId) {
    return (delete(downloadRecords)..where((t) => t.taskId.equals(taskId)))
        .go();
  }
}
