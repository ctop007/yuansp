import 'package:dio/dio.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

import '../contracts/source_execution_service.dart';

/// 源隔离 KV 读取回调。
typedef ReadSourceKvCallback = Future<String?> Function(
  String sourceId,
  String key,
);

/// 源隔离 KV 写入回调。
typedef WriteSourceKvCallback = Future<void> Function(
  String sourceId,
  String key,
  String value,
);

/// 源隔离 KV 清理回调。
typedef ClearSourceKvCallback = Future<void> Function(String sourceId);

/// 执行器共享运行时上下文。
class SourceExecutionContext {
  const SourceExecutionContext({
    required this.dio,
    required this.readKv,
    required this.writeKv,
    required this.clearKv,
    required this.readAllKv,
    required this.emitLog,
    required this.defaultUserAgent,
    this.proxyServer,
    this.jsTimeout = const Duration(seconds: 15),
  });

  /// 公共 HTTP 客户端。
  final Dio dio;

  /// 读取源 KV。
  final ReadSourceKvCallback readKv;

  /// 写入源 KV。
  final WriteSourceKvCallback writeKv;

  /// 清理源 KV。
  final ClearSourceKvCallback clearKv;

  /// 批量读取指定源当前所有已缓存 KV（供 Legacy 垫片预热同步字典）。
  final Future<Map<String, String>> Function(String sourceId) readAllKv;

  /// 输出实时调试日志。
  final void Function(String sourceId, SourceLogLevel level, String message)
      emitLog;

  /// 默认客户端 User-Agent。
  final String defaultUserAgent;

  /// 可选本地媒体代理服务器，用于打包需要请求头或解密的流与文件。
  final LocalMediaProxyServer? proxyServer;

  /// JS 脚本单次调用超时时间。
  final Duration jsTimeout;
}

/// 单个源引擎执行器抽象契约。
abstract class SourceExecutor {
  /// 加载源首页顶部分类 Tab 列表。
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source);

  /// 加载分页内容区块。
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  });

  /// 站内关键词搜索。
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  });

  /// 加载长视频详情页。
  Future<VideoDetail> loadVideoDetail(SourceManifest source, PageTarget target);

  /// 解析剧集最终可播放流。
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

  /// 清理该执行器针对指定源的内存或实例缓存。
  Future<void> clearSourceCache(String sourceId) async {}

  /// 释放执行器资源。
  Future<void> dispose() async {}
}
