import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../contracts/source_execution_service.dart';
import '../utils/url_template.dart';
import 'source_executor.dart';

/// 标准苹果 CMS（MacCMS v10 JSON/XML）影视采集源执行器。
class CmsV10SourceExecutor extends SourceExecutor {
  CmsV10SourceExecutor(this._context);

  final SourceExecutionContext _context;

  /// 按 `sourceId -> episodeId -> PlayableStream` 缓存剧集直链以便延迟播放解析。
  final Map<String, Map<String, PlayableStream>> _episodeStreamCache = {};

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    final payload = await _requestCms(source, const {'ac': 'list', 'pg': '1'});
    final customFilters = _parseConfiguredFilters(source);

    final tabs = <CategoryTab>[
      CategoryTab(
        id: '',
        title: '最新推荐',
        target: const PageTarget(type: 'home', id: '', title: '最新推荐'),
        filters: customFilters,
      ),
    ];

    for (final cat in payload.categories) {
      if (cat.id.isEmpty || cat.name.isEmpty) continue;
      tabs.add(
        CategoryTab(
          id: cat.id,
          title: cat.name,
          target: PageTarget(type: 'category', id: cat.id, title: cat.name),
          filters: customFilters,
        ),
      );
    }

    return tabs;
  }

  @override
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  }) async {
    final detailAction = JsonHelpers.asString(
      source.config['listAction'],
      fallback: 'detail',
    );
    final query = <String, String>{
      'ac': detailAction,
      'pg': page.toString(),
    };
    if (target.id.isNotEmpty && target.id != 'all' && target.id != 'home') {
      query['t'] = target.id;
    }
    filters.forEach((k, v) {
      final val = v.trim();
      if (val.isNotEmpty && val != 'all') {
        query[k] = val;
      }
    });

    final payload = await _requestCms(source, query);
    final items = payload.videos
        .map((v) => _videoToMediaItem(source, v))
        .toList();
    final hasMore = payload.pagecount > 0
        ? page < payload.pagecount
        : items.length >= (payload.limit > 0 ? payload.limit : pageSize);

    return ContentPage(
      sections: [
        ContentSection(
          id: target.id.isEmpty ? 'latest' : target.id,
          title: target.title,
          layoutHint: LayoutHint.posterGrid,
          items: items,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
      filters: _parseConfiguredFilters(source),
    );
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    final searchAction = JsonHelpers.asString(
      source.config['searchAction'],
      fallback: 'detail',
    );
    final query = <String, String>{
      'ac': searchAction,
      'wd': keyword.trim(),
      'pg': page.toString(),
    };
    filters.forEach((k, v) {
      final val = v.trim();
      if (val.isNotEmpty && val != 'all') {
        query[k] = val;
      }
    });

    final payload = await _requestCms(source, query);
    final items = payload.videos
        .map((v) => _videoToMediaItem(source, v))
        .toList();
    final hasMore = payload.pagecount > 0
        ? page < payload.pagecount
        : items.length >= (payload.limit > 0 ? payload.limit : 20);

    return ContentPage(
      sections: [
        ContentSection(
          id: 'cms_search',
          title: '搜索结果',
          layoutHint: LayoutHint.posterGrid,
          items: items,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
    );
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final id = target.id.trim();
    if (id.isEmpty) {
      throw YspException(
        YspErrorCode.notFound,
        '缺少影片 ID',
        sourceId: source.id,
      );
    }

    final payload = await _requestCms(source, {'ac': 'detail', 'ids': id});
    if (payload.videos.isEmpty) {
      throw YspException(
        YspErrorCode.notFound,
        '未找到 ID 为 $id 的影片详情',
        sourceId: source.id,
      );
    }

    final vod = payload.videos.first;
    final routes = _parsePlayRoutes(source, vod);

    final streamMap = _episodeStreamCache.putIfAbsent(source.id, () => {});
    for (final route in routes) {
      for (final ep in route.episodes) {
        if (ep.stream != null) {
          streamMap[ep.id] = ep.stream!;
        }
      }
    }

    return VideoDetail(
      id: vod.id,
      sourceId: source.id,
      title: vod.name,
      cover: vod.pic != null && vod.pic!.isNotEmpty
          ? MediaResource(url: vod.pic!, headers: source.headers)
          : null,
      score: vod.score,
      year: vod.year,
      region: vod.area,
      tags: _splitCsv(vod.typeName),
      actors: _splitCsv(vod.actor),
      directors: _splitCsv(vod.director),
      summary: UrlTemplate.stripHtmlTags(vod.content),
      remarks: vod.remarks,
      routes: routes,
    );
  }

  @override
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  }) async {
    if (existing != null && existing.url.isNotEmpty) {
      return existing;
    }

    final cached = _episodeStreamCache[source.id]?[episodeId];
    if (cached != null) return cached;

    // 若缓存未命中且 episodeId 形如 vodId::routeIdx::epIdx，回查详情再定位
    final parts = episodeId.split('::');
    if (parts.length == 3 && parts.first.isNotEmpty) {
      final detail = await loadVideoDetail(
        source,
        PageTarget(type: 'detail', id: parts.first),
      );
      for (final route in detail.routes) {
        for (final ep in route.episodes) {
          if (ep.id == episodeId && ep.stream != null) {
            return ep.stream!;
          }
        }
      }
    }

    throw YspException(
      YspErrorCode.notFound,
      '无法解析 CMS 剧集播放流: $episodeId',
      sourceId: source.id,
    );
  }

  @override
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  ) async {
    return CreatorProfile(id: creatorId, name: creatorId);
  }

  @override
  Future<void> clearSourceCache(String sourceId) async {
    _episodeStreamCache.remove(sourceId);
  }

  Future<_CmsPayload> _requestCms(
    SourceManifest source,
    Map<String, String> queryParams,
  ) async {
    final apiBase = JsonHelpers.asString(source.config['apiBase']).trim();
    if (apiBase.isEmpty) {
      throw YspException(
        YspErrorCode.schemaInvalid,
        'CMS 源缺少 config.apiBase 配置',
        sourceId: source.id,
      );
    }

    final baseUri = Uri.parse(apiBase);
    final mergedQuery = <String, String>{
      ...baseUri.queryParameters,
      ...queryParams,
    };
    final targetUri = baseUri.replace(queryParameters: mergedQuery);
    final configHeaders = JsonHelpers.asStringMap(source.config['headers']);

    _context.emitLog(
      source.id,
      SourceLogLevel.debug,
      '请求 CMS 接口: $targetUri',
    );

    final String bodyText;
    try {
      final response = await _context.dio.get<String>(
        targetUri.toString(),
        options: Options(
          headers: {
            'User-Agent': _context.defaultUserAgent,
            ...source.headers,
            ...configHeaders,
          },
          responseType: ResponseType.plain,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          'CMS 接口请求失败，状态码: $status',
          sourceId: source.id,
        );
      }
      bodyText = response.data ?? '';
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw YspException(
          YspErrorCode.networkTimeout,
          'CMS 接口请求超时',
          sourceId: source.id,
          cause: e,
        );
      }
      throw YspException(
        YspErrorCode.networkUnreachable,
        'CMS 接口网络异常: ${e.message ?? e.type.name}',
        sourceId: source.id,
        cause: e,
      );
    }

    final formatHint = JsonHelpers.asString(
      source.config['format'],
      fallback: 'auto',
    ).toLowerCase();
    final trimmed = bodyText.trimLeft();
    if (formatHint == 'xml' ||
        (formatHint == 'auto' && trimmed.startsWith('<'))) {
      return _parseXmlPayload(source, trimmed);
    }
    return _parseJsonPayload(source, trimmed);
  }

  _CmsPayload _parseJsonPayload(SourceManifest source, String jsonText) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      throw YspException(
        YspErrorCode.parseError,
        'CMS JSON 解析失败: ${e.message}',
        sourceId: source.id,
        cause: e,
      );
    }
    if (decoded is! Map) {
      throw YspException(
        YspErrorCode.parseError,
        'CMS 响应体不是有效 JSON 对象',
        sourceId: source.id,
      );
    }

    final map = JsonHelpers.asMap(decoded);
    final categories = <_CmsCategory>[];
    final rawClass = map['class'];
    if (rawClass is List) {
      for (final item in rawClass) {
        if (item is Map) {
          final cm = JsonHelpers.asMap(item);
          categories.add(
            _CmsCategory(
              id: JsonHelpers.asString(cm['type_id']),
              name: JsonHelpers.asString(cm['type_name']),
            ),
          );
        }
      }
    }

    final videos = <_CmsVod>[];
    final rawList = map['list'];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is Map) {
          final vm = JsonHelpers.asMap(item);
          videos.add(
            _CmsVod(
              id: JsonHelpers.asString(vm['vod_id']),
              name: JsonHelpers.asString(vm['vod_name']),
              pic: JsonHelpers.asNullableString(vm['vod_pic']),
              remarks: JsonHelpers.asNullableString(vm['vod_remarks']),
              score: JsonHelpers.asNullableString(
                vm['vod_score'] ?? vm['vod_douban_score'],
              ),
              year: JsonHelpers.asNullableString(vm['vod_year']),
              area: JsonHelpers.asNullableString(vm['vod_area']),
              typeName: JsonHelpers.asString(vm['type_name']),
              actor: JsonHelpers.asString(vm['vod_actor']),
              director: JsonHelpers.asString(vm['vod_director']),
              content: JsonHelpers.asString(vm['vod_content'] ?? vm['vod_blurb']),
              updatedAt: JsonHelpers.asNullableString(vm['vod_time']),
              playFrom: JsonHelpers.asString(vm['vod_play_from']),
              playUrl: JsonHelpers.asString(vm['vod_play_url']),
            ),
          );
        }
      }
    }

    return _CmsPayload(
      page: JsonHelpers.asInt(map['page'], fallback: 1),
      pagecount: JsonHelpers.asInt(map['pagecount']),
      limit: JsonHelpers.asInt(map['limit'], fallback: 20),
      categories: categories,
      videos: videos,
    );
  }

  _CmsPayload _parseXmlPayload(SourceManifest source, String xmlText) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xmlText);
    } on XmlException catch (e) {
      throw YspException(
        YspErrorCode.parseError,
        'CMS XML 解析失败: ${e.message}',
        sourceId: source.id,
        cause: e,
      );
    }

    final categories = <_CmsCategory>[];
    for (final ty in doc.findAllElements('ty')) {
      final id = ty.getAttribute('id') ?? '';
      final name = ty.innerText.trim();
      if (id.isNotEmpty && name.isNotEmpty) {
        categories.add(_CmsCategory(id: id, name: name));
      }
    }

    final listEl = doc.findAllElements('list').firstOrNull;
    final page = int.tryParse(listEl?.getAttribute('page') ?? '') ?? 1;
    final pagecount =
        int.tryParse(listEl?.getAttribute('pagecount') ?? '') ?? 0;
    final limit = int.tryParse(listEl?.getAttribute('pagesize') ?? '') ?? 20;

    final videos = <_CmsVod>[];
    for (final videoEl in doc.findAllElements('video')) {
      String textOf(String tag) =>
          videoEl.findElements(tag).firstOrNull?.innerText.trim() ?? '';

      final playFromList = <String>[];
      final playUrlList = <String>[];
      final dlEl = videoEl.findElements('dl').firstOrNull;
      if (dlEl != null) {
        for (final dd in dlEl.findElements('dd')) {
          final flag = dd.getAttribute('flag')?.trim() ?? '默认线路';
          playFromList.add(flag);
          playUrlList.add(dd.innerText.trim());
        }
      }

      videos.add(
        _CmsVod(
          id: textOf('id'),
          name: textOf('name'),
          pic: textOf('pic').isEmpty ? null : textOf('pic'),
          remarks: textOf('note').isEmpty ? null : textOf('note'),
          score: textOf('score').isEmpty ? null : textOf('score'),
          year: textOf('year').isEmpty ? null : textOf('year'),
          area: textOf('area').isEmpty ? null : textOf('area'),
          typeName: textOf('type'),
          actor: textOf('actor'),
          director: textOf('director'),
          content: textOf('des'),
          updatedAt: textOf('last').isEmpty ? null : textOf('last'),
          playFrom: playFromList.join(r'$$$'),
          playUrl: playUrlList.join(r'$$$'),
        ),
      );
    }

    return _CmsPayload(
      page: page,
      pagecount: pagecount,
      limit: limit,
      categories: categories,
      videos: videos,
    );
  }

  MediaItem _videoToMediaItem(SourceManifest source, _CmsVod vod) {
    return MediaItem(
      id: vod.id,
      sourceId: source.id,
      title: vod.name,
      subtitle: vod.remarks ?? (vod.typeName.isNotEmpty ? vod.typeName : null),
      summary: vod.content.isNotEmpty
          ? UrlTemplate.stripHtmlTags(vod.content)
          : null,
      cover: vod.pic != null && vod.pic!.isNotEmpty
          ? MediaResource(url: vod.pic!, headers: source.headers)
          : null,
      badge: vod.remarks,
      score: vod.score == '0.0' || vod.score == '0' ? null : vod.score,
      updatedAt: vod.updatedAt,
      detailTarget: PageTarget(type: 'detail', id: vod.id, title: vod.name),
    );
  }

  List<PlayRoute> _parsePlayRoutes(SourceManifest source, _CmsVod vod) {
    if (vod.playUrl.trim().isEmpty) return const [];
    final fromParts = vod.playFrom.isNotEmpty
        ? vod.playFrom.split(r'$$$')
        : const <String>[];
    final urlGroups = vod.playUrl.split(r'$$$');

    final routes = <PlayRoute>[];
    for (var rIdx = 0; rIdx < urlGroups.length; rIdx++) {
      final rawGroup = urlGroups[rIdx].trim();
      if (rawGroup.isEmpty) continue;
      final routeName = (rIdx < fromParts.length && fromParts[rIdx].trim().isNotEmpty)
          ? fromParts[rIdx].trim()
          : '线路 ${rIdx + 1}';

      final epEntries = rawGroup.split('#').where((e) => e.trim().isNotEmpty).toList();
      final episodes = <EpisodeItem>[];
      for (var eIdx = 0; eIdx < epEntries.length; eIdx++) {
        final entry = epEntries[eIdx].trim();
        final dollarIdx = entry.indexOf(r'$');
        final String epTitle;
        final String epUrl;
        if (dollarIdx >= 0) {
          epTitle = entry.substring(0, dollarIdx).trim();
          epUrl = entry.substring(dollarIdx + 1).trim();
        } else {
          epTitle = epEntries.length == 1 ? '正片' : '第${eIdx + 1}集';
          epUrl = entry;
        }
        if (epUrl.isEmpty) continue;

        final epId = '${vod.id}::$rIdx::$eIdx';
        final lowerUrl = epUrl.toLowerCase();
        final isDirectMedia =
            lowerUrl.contains('.m3u8') ||
            lowerUrl.contains('.mp4') ||
            lowerUrl.contains('.flv') ||
            lowerUrl.contains('.mpd');
        final stream = PlayableStream(
          url: epUrl,
          format: UrlTemplate.inferStreamFormat(epUrl),
          headers: source.headers,
          sniff: isDirectMedia
              ? null
              : SniffSpec(pageUrl: epUrl, headers: source.headers),
        );
        episodes.add(
          EpisodeItem(
            id: epId,
            title: epTitle.isEmpty ? '第${eIdx + 1}集' : epTitle,
            stream: stream,
            index: eIdx,
          ),
        );
      }

      if (episodes.isNotEmpty) {
        routes.add(
          PlayRoute(
            id: 'route_$rIdx',
            name: routeName,
            episodes: episodes,
          ),
        );
      }
    }
    return routes;
  }

  List<FilterGroup> _parseConfiguredFilters(SourceManifest source) {
    final raw = source.config['filters'];
    if (raw is! List) return const [];
    final out = <FilterGroup>[];
    for (final item in raw) {
      if (item is Map) {
        out.add(FilterGroup.fromJson(JsonHelpers.asMap(item)));
      }
    }
    return out;
  }

  List<String> _splitCsv(String raw) {
    if (raw.trim().isEmpty) return const [];
    return raw
        .split(RegExp(r'[,/，]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}

class _CmsCategory {
  const _CmsCategory({required this.id, required this.name});
  final String id;
  final String name;
}

class _CmsVod {
  const _CmsVod({
    required this.id,
    required this.name,
    this.pic,
    this.remarks,
    this.score,
    this.year,
    this.area,
    this.typeName = '',
    this.actor = '',
    this.director = '',
    this.content = '',
    this.updatedAt,
    this.playFrom = '',
    this.playUrl = '',
  });

  final String id;
  final String name;
  final String? pic;
  final String? remarks;
  final String? score;
  final String? year;
  final String? area;
  final String typeName;
  final String actor;
  final String director;
  final String content;
  final String? updatedAt;
  final String playFrom;
  final String playUrl;
}

class _CmsPayload {
  const _CmsPayload({
    required this.page,
    required this.pagecount,
    required this.limit,
    required this.categories,
    required this.videos,
  });

  final int page;
  final int pagecount;
  final int limit;
  final List<_CmsCategory> categories;
  final List<_CmsVod> videos;
}
