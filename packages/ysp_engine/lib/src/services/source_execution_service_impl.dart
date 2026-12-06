import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto_pkg;
import 'package:dio/dio.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

import '../contracts/js_runtime_bridge.dart';
import '../contracts/source_execution_service.dart';
import '../executors/catalog_source_executor.dart';
import '../executors/cms_v10_source_executor.dart';
import '../executors/declarative_rule_executor.dart';
import '../executors/network_media_source_executor.dart';
import '../executors/script_js_executor.dart';
import '../executors/source_executor.dart';
import '../utils/danmaku_parser.dart';
import '../utils/m3u_parser.dart';
import '../utils/url_template.dart';

/// 统一源执行服务门面生产实现。
///
/// 屏蔽 `catalog`、`cms`、`rule`、`js` 与 `legacyJsV1` 五种执行差异，
/// 并内置源隔离 KV 存储、并发流式聚合搜索、弹幕解析、源导入嗅探与代理自动打包。
class SourceExecutionServiceImpl implements SourceExecutionService {
  SourceExecutionServiceImpl({
    JsRuntimeBridge Function()? jsBridgeFactory,
    LocalMediaProxyServer? proxyServer,
    Dio? dio,
    ReadSourceKvCallback? readKv,
    WriteSourceKvCallback? writeKv,
    ClearSourceKvCallback? clearKv,
    Future<Map<String, String>> Function(String sourceId)? readAllKv,
    Duration jsTimeout = const Duration(seconds: 15),
    String defaultUserAgent = _defaultUa,
  })  : _proxyServer = proxyServer,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 25),
                followRedirects: true,
                maxRedirects: 5,
              ),
            ),
        _ownsDio = dio == null,
        _externalReadKv = readKv,
        _externalWriteKv = writeKv,
        _externalClearKv = clearKv,
        _externalReadAllKv = readAllKv {
    _context = SourceExecutionContext(
      dio: _dio,
      readKv: _handleReadKv,
      writeKv: _handleWriteKv,
      clearKv: _handleClearKv,
      readAllKv: _handleReadAllKv,
      emitLog: _emitLog,
      defaultUserAgent: defaultUserAgent,
      proxyServer: _proxyServer,
      jsTimeout: jsTimeout,
    );

    _catalogExecutor = CatalogSourceExecutor(_context);
    _networkExecutor = NetworkMediaSourceExecutor(_context);
    _cmsExecutor = CmsV10SourceExecutor(_context);
    _ruleExecutor = DeclarativeRuleExecutor(_context);
    _jsExecutor = ScriptJsExecutor(
      _context,
      jsBridgeFactory: jsBridgeFactory,
    );
    _hasCustomJsBridgeFactory = jsBridgeFactory != null;
  }

  static const String _defaultUa =
      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  final LocalMediaProxyServer? _proxyServer;
  final Dio _dio;
  final bool _ownsDio;
  final ReadSourceKvCallback? _externalReadKv;
  final WriteSourceKvCallback? _externalWriteKv;
  final ClearSourceKvCallback? _externalClearKv;
  final Future<Map<String, String>> Function(String sourceId)? _externalReadAllKv;

  final Map<String, Map<String, String>> _memoryKv = {};
  final StreamController<SourceLogEntry> _logsController =
      StreamController<SourceLogEntry>.broadcast();

  late final SourceExecutionContext _context;
  late final CatalogSourceExecutor _catalogExecutor;
  late final NetworkMediaSourceExecutor _networkExecutor;
  late final CmsV10SourceExecutor _cmsExecutor;
  late final DeclarativeRuleExecutor _ruleExecutor;
  late final ScriptJsExecutor _jsExecutor;
  late final bool _hasCustomJsBridgeFactory;

  bool _disposed = false;

  @override
  Stream<SourceLogEntry> get logsStream => _logsController.stream;

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    _emitLog(source.id, SourceLogLevel.info, '加载源首页分类 Tab (${source.engineType.name})');
    try {
      return await _executorFor(source).loadHomeTabs(source);
    } on Object catch (e) {
      _emitLog(source.id, SourceLogLevel.error, '加载首页 Tab 失败: $e');
      rethrow;
    }
  }

  @override
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  }) async {
    _emitLog(
      source.id,
      SourceLogLevel.debug,
      '加载分页内容: target=${target.type}:${target.id}, page=$page',
    );
    try {
      final result = await _executorFor(source).loadSectionPage(
        source,
        target,
        page: page,
        pageSize: pageSize,
        filters: filters,
      );
      return _wrapPageStreams(result);
    } on Object catch (e) {
      _emitLog(source.id, SourceLogLevel.error, '加载分页失败: $e');
      rethrow;
    }
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    _emitLog(source.id, SourceLogLevel.info, '执行站内搜索: "$keyword" (第 $page 页)');
    try {
      final result = await _executorFor(source).search(
        source,
        keyword,
        page: page,
        filters: filters,
      );
      return _wrapPageStreams(result);
    } on Object catch (e) {
      _emitLog(source.id, SourceLogLevel.error, '搜索失败: $e');
      rethrow;
    }
  }

  @override
  Stream<AggregateSearchResult> aggregateSearch(
    List<SourceManifest> sources,
    String keyword, {
    int page = 1,
  }) {
    if (sources.isEmpty) {
      return const Stream.empty();
    }

    final controller = StreamController<AggregateSearchResult>();
    var remaining = sources.length;

    for (final source in sources) {
      unawaited(() async {
        final sw = Stopwatch()..start();
        try {
          final pageRes = await search(source, keyword, page: page);
          sw.stop();
          if (!controller.isClosed) {
            controller.add(
              AggregateSearchResult(
                source: source,
                items: pageRes.allItems,
                elapsedMs: sw.elapsedMilliseconds,
              ),
            );
          }
        } on Object catch (e) {
          sw.stop();
          final yspErr = e is YspException
              ? e
              : YspException(
                  YspErrorCode.scriptError,
                  e.toString(),
                  sourceId: source.id,
                  cause: e,
                );
          if (!controller.isClosed) {
            controller.add(
              AggregateSearchResult(
                source: source,
                items: const [],
                elapsedMs: sw.elapsedMilliseconds,
                error: yspErr,
              ),
            );
          }
        } finally {
          remaining--;
          if (remaining <= 0 && !controller.isClosed) {
            await controller.close();
          }
        }
      }());
    }

    return controller.stream;
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    _emitLog(source.id, SourceLogLevel.info, '加载视频详情: ${target.id}');
    try {
      final detail = await _executorFor(source).loadVideoDetail(source, target);
      return _wrapDetailStreams(detail);
    } on Object catch (e) {
      _emitLog(source.id, SourceLogLevel.error, '加载视频详情失败: $e');
      rethrow;
    }
  }

  @override
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  }) async {
    _emitLog(source.id, SourceLogLevel.info, '解析播放流: $episodeId');
    try {
      final stream = await _executorFor(source).resolvePlayStream(
        source,
        episodeId: episodeId,
        existing: existing,
      );
      return _wrapStreamWithProxyIfNeeded(stream);
    } on Object catch (e) {
      _emitLog(source.id, SourceLogLevel.error, '解析播放流失败: $e');
      rethrow;
    }
  }

  @override
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  ) async {
    _emitLog(source.id, SourceLogLevel.debug, '加载创作者资料: $creatorId');
    return _executorFor(source).loadCreatorProfile(source, creatorId);
  }

  @override
  Future<List<DanmakuItem>> loadDanmaku(
    SourceManifest source,
    String url,
  ) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return const [];

    // 支持内置源内联弹幕（inline://<videoId>）
    if (trimmed.startsWith('inline://')) {
      final videoId = trimmed.substring('inline://'.length);
      final rawDetails = source.config['details'];
      if (rawDetails is Map && rawDetails[videoId] is Map) {
        final detailMap = JsonHelpers.asMap(rawDetails[videoId]);
        final rawDanmaku = detailMap['danmaku'];
        if (rawDanmaku is List) {
          return rawDanmaku
              .whereType<Map>()
              .map((m) => DanmakuItem.fromJson(JsonHelpers.asMap(m)))
              .toList(growable: false);
        }
      }
      return const [];
    }

    _emitLog(source.id, SourceLogLevel.debug, '拉取弹幕数据: $trimmed');
    try {
      final resp = await _dio.get<String>(
        trimmed,
        options: Options(
          headers: {
            'User-Agent': _context.defaultUserAgent,
            ...source.headers,
          },
          responseType: ResponseType.plain,
        ),
      );
      final body = resp.data ?? '';
      return DanmakuParser.parse(body);
    } on DioException catch (e) {
      _emitLog(
        source.id,
        SourceLogLevel.warn,
        '拉取弹幕失败: ${e.message ?? e.type.name}',
      );
      return const [];
    }
  }

  @override
  Future<SourceManifest> validateAndInspectSource(String rawContent) async {
    var text = rawContent.trim();
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1).trim();
    }
    if (text.isEmpty) {
      throw const YspException(
        YspErrorCode.schemaInvalid,
        '源内容为空，请输入有效的 .ysp.json、.m3u 或 JS 脚本',
      );
    }

    // 1. 嗅探 JSON 格式（.ysp.json 或裸 CMS 配置）
    if (text.startsWith('{')) {
      final dynamic decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException catch (e) {
        throw YspException(
          YspErrorCode.schemaInvalid,
          'JSON 格式错误: ${e.message}',
          cause: e,
        );
      }
      if (decoded is! Map) {
        throw const YspException(
          YspErrorCode.schemaInvalid,
          '源清单根节点必须是 JSON 对象',
        );
      }
      final map = JsonHelpers.asMap(decoded);
      final manifest = SourceManifest.fromJson(map);
      final result = ManifestValidator.validateSource(manifest);
      if (!result.isValid) {
        throw YspException(
          YspErrorCode.schemaInvalid,
          result.errors.join('；'),
          sourceId: manifest.id.isEmpty ? null : manifest.id,
        );
      }
      return manifest;
    }

    // 2. 嗅探 M3U / IPTV 播放列表格式
    if (M3uParser.looksLikeM3u(text)) {
      final playlist = M3uParser.parse(text);
      if (playlist.channels.isEmpty) {
        throw const YspException(
          YspErrorCode.schemaInvalid,
          'M3U 清单中未解析到有效媒体流地址',
        );
      }
      final hash8 = crypto_pkg.sha256
          .convert(utf8.encode(text))
          .toString()
          .substring(0, 8);
      final sourceId = 'local.m3u.$hash8';
      final tabs = <Map<String, dynamic>>[];
      final sections = <Map<String, dynamic>>[];
      for (final grp in playlist.groups) {
        final grpChannels =
            playlist.channels.where((c) => c.group == grp).toList();
        final items = grpChannels
            .map(
              (ch) => MediaItem(
                id: ch.id,
                sourceId: sourceId,
                title: ch.title,
                subtitle: ch.group,
                cover: ch.logo != null ? MediaResource(url: ch.logo!) : null,
                badge: '直播',
                playStream: PlayableStream(
                  url: ch.url,
                  format: UrlTemplate.inferStreamFormat(ch.url),
                  headers: ch.headers,
                ),
                canDownload: false,
                extra: {'group': ch.group},
              ).toJson(),
            )
            .toList(growable: false);
        tabs.add({
          'id': grp,
          'title': grp,
          'target': {'type': 'category', 'id': grp, 'title': grp},
          'layoutHint': 'landscapeGrid',
        });
        sections.add({
          'id': grp,
          'title': grp,
          'layoutHint': 'landscapeGrid',
          'items': items,
        });
      }

      final manifest = SourceManifest(
        id: sourceId,
        name: playlist.title,
        version: '1.0.0',
        description: '从 M3U 播放列表导入（共 ${playlist.channels.length} 个频道）',
        engineType: SourceEngineType.catalog,
        capabilities: const [
          SourceCapability.home,
          SourceCapability.search,
          SourceCapability.play,
        ],
        config: {
          'tabs': tabs,
          'sections': sections,
          'm3uContent': text,
        },
      );
      final result = ManifestValidator.validateSource(manifest);
      if (!result.isValid) {
        throw YspException(
          YspErrorCode.schemaInvalid,
          result.errors.join('；'),
          sourceId: manifest.id,
        );
      }
      return manifest;
    }

    // 3. 嗅探 Legacy v1 JS 或 YSP-v2 JS 脚本
    final isLegacyJs = _looksLikeLegacyV1Js(text);
    final isV2Js = _looksLikeV2Js(text);
    if (isLegacyJs || isV2Js) {
      final hash8 = crypto_pkg.sha256
          .convert(utf8.encode(text))
          .toString()
          .substring(0, 8);

      if (isLegacyJs) {
        var draft = _extractLegacyStubByRegex(text, fallbackHash: hash8);
        if (_hasCustomJsBridgeFactory) {
          try {
            draft = await _jsExecutor.inspectLegacyConfig(draft);
          } on Object {
            // 若静态分析或无网络导致执行 getModuleConfig 失败，保留正则探测结果兜底
          }
        }
        final result = ManifestValidator.validateSource(draft);
        if (!result.isValid) {
          throw YspException(
            YspErrorCode.schemaInvalid,
            result.errors.join('；'),
            sourceId: draft.id,
          );
        }
        return draft;
      }

      final manifest = SourceManifest(
        id: 'local.js.$hash8',
        name: '本地 JS 扩展源 ($hash8)',
        version: '1.0.0',
        engineType: SourceEngineType.js,
        capabilities: const [
          SourceCapability.home,
          SourceCapability.search,
          SourceCapability.detail,
          SourceCapability.play,
        ],
        scriptCode: text,
      );
      final result = ManifestValidator.validateSource(manifest);
      if (!result.isValid) {
        throw YspException(
          YspErrorCode.schemaInvalid,
          result.errors.join('；'),
          sourceId: manifest.id,
        );
      }
      return manifest;
    }

    throw const YspException(
      YspErrorCode.schemaInvalid,
      '无法识别的源格式，请提供有效的 .ysp.json、.m3u 或 JS 模块脚本',
    );
  }

  @override
  Future<void> clearSourceCache(String sourceId) async {
    await _handleClearKv(sourceId);
    await _catalogExecutor.clearSourceCache(sourceId);
    await _networkExecutor.clearSourceCache(sourceId);
    await _cmsExecutor.clearSourceCache(sourceId);
    await _ruleExecutor.clearSourceCache(sourceId);
    await _jsExecutor.clearSourceCache(sourceId);
    _emitLog(sourceId, SourceLogLevel.info, '已清理源缓存与脚本运行时池');
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _catalogExecutor.dispose();
    await _networkExecutor.dispose();
    await _cmsExecutor.dispose();
    await _ruleExecutor.dispose();
    await _jsExecutor.dispose();
    if (_ownsDio) {
      _dio.close(force: true);
    }
    await _logsController.close();
  }

  SourceExecutor _executorFor(SourceManifest source) {
    if (NetworkMediaSourceExecutor.handlesSource(source)) {
      return _networkExecutor;
    }
    return switch (source.engineType) {
      SourceEngineType.catalog => _catalogExecutor,
      SourceEngineType.cms => _cmsExecutor,
      SourceEngineType.rule => _ruleExecutor,
      SourceEngineType.js || SourceEngineType.legacyJsV1 => _jsExecutor,
    };
  }

  ContentPage _wrapPageStreams(ContentPage page) {
    final proxy = _proxyServer;
    if (proxy == null || !proxy.isRunning) return page;

    final wrappedSections = page.sections.map((sec) {
      final wrappedItems = sec.items.map((item) {
        final stream = item.playStream;
        if (stream == null) return item;
        final wrapped = _wrapStreamWithProxyIfNeeded(stream);
        return MediaItem(
          id: item.id,
          sourceId: item.sourceId,
          title: item.title,
          subtitle: item.subtitle,
          summary: item.summary,
          cover: item.cover,
          aspectRatio: item.aspectRatio,
          badge: item.badge,
          score: item.score,
          durationSec: item.durationSec,
          durationText: item.durationText,
          likeCount: item.likeCount,
          updatedAt: item.updatedAt,
          tags: item.tags,
          creatorId: item.creatorId,
          creatorName: item.creatorName,
          creatorAvatar: item.creatorAvatar,
          hasCreatorPage: item.hasCreatorPage,
          playStream: wrapped,
          detailTarget: item.detailTarget,
          nextTarget: item.nextTarget,
          canDownload: item.canDownload,
          isShortVideo: item.isShortVideo,
          extra: item.extra,
        );
      }).toList(growable: false);

      return ContentSection(
        id: sec.id,
        title: sec.title,
        layoutHint: sec.layoutHint,
        moreTarget: sec.moreTarget,
        items: wrappedItems,
        cacheTtlSec: sec.cacheTtlSec,
      );
    }).toList(growable: false);

    return ContentPage(
      sections: wrappedSections,
      hasMore: page.hasMore,
      nextPage: page.nextPage,
      filters: page.filters,
      searchOnlyHint: page.searchOnlyHint,
    );
  }

  VideoDetail _wrapDetailStreams(VideoDetail detail) {
    final proxy = _proxyServer;
    if (proxy == null || !proxy.isRunning) return detail;

    final wrappedRoutes = detail.routes.map((route) {
      final wrappedEpisodes = route.episodes.map((ep) {
        if (ep.stream == null) return ep;
        return EpisodeItem(
          id: ep.id,
          title: ep.title,
          stream: _wrapStreamWithProxyIfNeeded(ep.stream!),
          durationSec: ep.durationSec,
          index: ep.index,
        );
      }).toList(growable: false);
      return PlayRoute(
        id: route.id,
        name: route.name,
        episodes: wrappedEpisodes,
      );
    }).toList(growable: false);

    return VideoDetail(
      id: detail.id,
      sourceId: detail.sourceId,
      title: detail.title,
      cover: detail.cover,
      score: detail.score,
      year: detail.year,
      region: detail.region,
      tags: detail.tags,
      actors: detail.actors,
      directors: detail.directors,
      summary: detail.summary,
      remarks: detail.remarks,
      originName: detail.originName,
      originUrl: detail.originUrl,
      routes: wrappedRoutes,
      recommendations: detail.recommendations,
      danmakuUrl: detail.danmakuUrl,
    );
  }

  PlayableStream _wrapStreamWithProxyIfNeeded(PlayableStream stream) {
    final proxy = _proxyServer;
    final wrappedAlts = stream.alternatives
        .map(_wrapStreamWithProxyIfNeeded)
        .toList(growable: false);

    if (proxy == null || !proxy.isRunning || stream.url.isEmpty) {
      return wrappedAlts.isEmpty
          ? stream
          : stream.copyWith(alternatives: wrappedAlts);
    }

    final needsProxy =
        stream.headers.isNotEmpty || (stream.decrypt?.isEnabled ?? false);
    final alreadyProxied = stream.url.startsWith(proxy.baseUrl);
    final nextUrl = (needsProxy && !alreadyProxied)
        ? proxy.buildReverseProxyUrl(
            stream.url,
            headers: stream.headers,
            decrypt: stream.decrypt,
          )
        : stream.url;

    return stream.copyWith(
      url: nextUrl,
      alternatives: wrappedAlts,
    );
  }

  bool _looksLikeLegacyV1Js(String code) {
    return code.contains('getModuleConfig') ||
        code.contains('getCommonList') ||
        code.contains('initModel') ||
        code.contains('getVideoPlayUrl');
  }

  bool _looksLikeV2Js(String code) {
    return code.contains('getHomeTabs') ||
        code.contains('getSectionPage') ||
        code.contains('resolvePlayStream');
  }

  SourceManifest _extractLegacyStubByRegex(
    String scriptCode, {
    required String fallbackHash,
  }) {
    String? matchField(String key) {
      final m = RegExp(
        '''['"]?$key['"]?\\s*[:=]\\s*['"]([^'"]+)['"]''',
      ).firstMatch(scriptCode);
      return m?.group(1)?.trim();
    }

    final mid = matchField('mid') ?? 'legacy.v1.$fallbackHash';
    final name = matchField('moduleName') ?? '旧版兼容脚本 ($fallbackHash)';
    final version = matchField('version') ?? '1.0.0';
    final desc = matchField('shortInfo') ?? matchField('info') ?? '';
    final hasSearch =
        RegExp(r'''['"]?hasSearch['"]?\s*[:=]\s*true''').hasMatch(scriptCode);

    return SourceManifest(
      id: mid,
      name: name,
      version: SemVer.tryParse(version) != null ? version : '1.0.0',
      protocolVersion: '1.0',
      description: desc,
      engineType: SourceEngineType.legacyJsV1,
      capabilities: [
        SourceCapability.home,
        if (hasSearch) SourceCapability.search,
        SourceCapability.detail,
        SourceCapability.play,
      ],
      scriptCode: scriptCode,
    );
  }

  Future<String?> _handleReadKv(String sourceId, String key) async {
    if (_externalReadKv != null) {
      final value = await _externalReadKv(sourceId, key);
      if (value != null) {
        _memoryKv.putIfAbsent(sourceId, () => {})[key] = value;
      }
      return value;
    }
    return _memoryKv[sourceId]?[key];
  }

  Future<void> _handleWriteKv(String sourceId, String key, String value) async {
    _memoryKv.putIfAbsent(sourceId, () => {})[key] = value;
    if (_externalWriteKv != null) {
      await _externalWriteKv(sourceId, key, value);
    }
  }

  Future<void> _handleClearKv(String sourceId) async {
    _memoryKv.remove(sourceId);
    if (_externalClearKv != null) {
      await _externalClearKv(sourceId);
    }
  }

  Future<Map<String, String>> _handleReadAllKv(String sourceId) async {
    if (_externalReadAllKv != null) {
      final loaded = await _externalReadAllKv(sourceId);
      _memoryKv[sourceId] = Map<String, String>.from(loaded);
      return loaded;
    }
    return Map<String, String>.from(_memoryKv[sourceId] ?? const {});
  }

  void _emitLog(String sourceId, SourceLogLevel level, String message) {
    if (_disposed || _logsController.isClosed) return;
    _logsController.add(
      SourceLogEntry(
        timestamp: DateTime.now(),
        sourceId: sourceId,
        level: level,
        message: message,
      ),
    );
  }
}
