import 'package:ysp_protocol/ysp_protocol.dart';

/// 源运行时日志级别。
enum SourceLogLevel {
  /// 调试信息。
  debug,

  /// 常规信息。
  info,

  /// 警告。
  warn,

  /// 错误。
  error,
}

/// 源运行时实时日志条目（供 App 调试面板订阅展示）。
class SourceLogEntry {
  const SourceLogEntry({
    required this.timestamp,
    required this.sourceId,
    required this.level,
    required this.message,
  });

  /// 产生时间。
  final DateTime timestamp;

  /// 来源 ID。
  final String sourceId;

  /// 日志级别。
  final SourceLogLevel level;

  /// 日志消息内容。
  final String message;
}

/// 跨源并发聚合搜索中单源返回的批次结果。
class AggregateSearchResult {
  const AggregateSearchResult({
    required this.source,
    required this.items,
    required this.elapsedMs,
    this.error,
  });

  /// 命中的源清单。
  final SourceManifest source;

  /// 本源搜索返回的条目列表。
  final List<MediaItem> items;

  /// 本次查询耗时（毫秒）。
  final int elapsedMs;

  /// 若失败则返回结构化异常。
  final YspException? error;

  /// 是否查询成功。
  bool get isSuccess => error == null;
}

/// 统一源执行服务门面契约（屏蔽 Catalog / MacCMS / Rule / JS / Legacy v1 五种执行差异）。
abstract class SourceExecutionService {
  /// 加载源首页顶部分类 Tab 列表。
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source);

  /// 加载任意分页区块或筛选列表。
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  });

  /// 在单个源内执行关键词搜索。
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  });

  /// 并发向多个已启用源发起聚合搜索，逐源流式吐出命中结果。
  Stream<AggregateSearchResult> aggregateSearch(
    List<SourceManifest> sources,
    String keyword, {
    int page = 1,
  });

  /// 加载长视频多线路详情信息。
  Future<VideoDetail> loadVideoDetail(SourceManifest source, PageTarget target);

  /// 解析剧集最终可播放地址（支持延迟解析与自动代理打包）。
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  });

  /// 加载创作者个人资料。
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  );

  /// 加载指定接口的弹幕列表。
  Future<List<DanmakuItem>> loadDanmaku(SourceManifest source, String url);

  /// 解析并校验用户输入/下载的源内容（自动识别 .ysp.json / .m3u / Legacy v1 .js）。
  Future<SourceManifest> validateAndInspectSource(String rawContent);

  /// 实时调试日志流。
  Stream<SourceLogEntry> get logsStream;

  /// 清理指定源的内存与 KV 缓存。
  Future<void> clearSourceCache(String sourceId);

  /// 释放所有资源。
  Future<void> dispose();
}
