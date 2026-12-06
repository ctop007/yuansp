import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:json_path/json_path.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

import '../contracts/source_execution_service.dart';
import '../utils/url_template.dart';
import 'source_executor.dart';

/// 通用声明式规则引擎执行器。
///
/// 支持 HTTP GET/POST、URL/Body 模板变量替换、响应字节加解密预处理，
/// 以及 JSONPath（`json_path`）、HTML CSS Selector（`html`）与 Regex 三类提取器。
class DeclarativeRuleExecutor extends SourceExecutor {
  DeclarativeRuleExecutor(this._context);

  final SourceExecutionContext _context;

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    final cfg = source.config;
    final globalFilters = _parseFilters(cfg['filters']);
    final rawTabs = cfg['tabs'];
    if (rawTabs is List && rawTabs.isNotEmpty) {
      final tabs = <CategoryTab>[];
      for (var i = 0; i < rawTabs.length; i++) {
        final raw = rawTabs[i];
        if (raw is! Map) continue;
        final map = JsonHelpers.asMap(raw);
        final parsed = CategoryTab.fromJson(map);
        final id = parsed.id.isNotEmpty ? parsed.id : 'tab_$i';
        final title = parsed.title.isNotEmpty ? parsed.title : '分类 ${i + 1}';
        tabs.add(
          CategoryTab(
            id: id,
            title: title,
            target: map['target'] is Map
                ? parsed.target
                : PageTarget(type: 'category', id: id, title: title),
            filters: parsed.filters.isNotEmpty ? parsed.filters : globalFilters,
            layoutHint: parsed.layoutHint,
          ),
        );
      }
      if (tabs.isNotEmpty) return tabs;
    }

    return [
      CategoryTab(
        id: 'home',
        title: '推荐',
        target: const PageTarget(type: 'home', id: 'home', title: '推荐'),
        filters: globalFilters,
      ),
    ];
  }

  @override
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  }) async {
    final cfg = source.config;
    final rule = _selectSectionRule(cfg, target);
    if (rule.isEmpty) {
      throw YspException(
        YspErrorCode.schemaInvalid,
        '未在 rule 配置中找到对应的列表抓取规则',
        sourceId: source.id,
      );
    }

    return _executeListRule(
      source,
      rule,
      target: target,
      page: page,
      pageSize: pageSize,
      filters: filters,
    );
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    final rawSearch = source.config['search'];
    if (rawSearch is! Map) {
      throw YspException(
        YspErrorCode.unsupportedEngine,
        '该规则源未配置 search 搜索规则',
        sourceId: source.id,
      );
    }
    final rule = JsonHelpers.asMap(rawSearch);
    return _executeListRule(
      source,
      rule,
      target: PageTarget(type: 'search', id: keyword, title: keyword),
      keyword: keyword,
      page: page,
      pageSize: 30,
      filters: filters,
    );
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final rawDetail = source.config['detail'];
    if (rawDetail is! Map) {
      return VideoDetail(
        id: target.id,
        sourceId: source.id,
        title: target.title ?? '',
      );
    }
    final rule = JsonHelpers.asMap(rawDetail);
    final baseUrl = JsonHelpers.asNullableString(source.config['baseUrl']);
    final reqCfg = JsonHelpers.asMap(rule['request']);

    final responseText = await _executeRequest(
      source,
      reqCfg,
      baseUrl: baseUrl,
      id: target.id,
      type: target.type,
      extra: target.extra,
    );

    final mode = _detectMode(rule['mode'], responseText);
    final fields = JsonHelpers.asMap(rule['fields']);

    final title = _extractFieldString(
          mode,
          responseText,
          fields['title']?.toString(),
          baseUrl: baseUrl,
        ) ??
        target.title ??
        '';
    final rawCover = _extractFieldString(
      mode,
      responseText,
      fields['cover']?.toString(),
      baseUrl: baseUrl,
      resolveAsUrl: true,
    );
    final score = _extractFieldString(
      mode,
      responseText,
      fields['score']?.toString(),
    );
    final year = _extractFieldString(
      mode,
      responseText,
      fields['year']?.toString(),
    );
    final region = _extractFieldString(
      mode,
      responseText,
      fields['region']?.toString(),
    );
    final remarks = _extractFieldString(
      mode,
      responseText,
      fields['remarks']?.toString(),
    );
    final summary = _extractFieldString(
          mode,
          responseText,
          fields['summary']?.toString(),
        ) ??
        '';
    final danmakuUrl = _extractFieldString(
      mode,
      responseText,
      fields['danmakuUrl']?.toString(),
      baseUrl: baseUrl,
      resolveAsUrl: true,
    );
    final actors = _extractFieldList(
      mode,
      responseText,
      fields['actors']?.toString(),
    );
    final directors = _extractFieldList(
      mode,
      responseText,
      fields['directors']?.toString(),
    );
    final tags = _extractFieldList(
      mode,
      responseText,
      fields['tags']?.toString(),
    );

    final routes = _extractDetailRoutes(
      source,
      mode: mode,
      responseText: responseText,
      routesCfg: JsonHelpers.asMap(rule['routes']),
      baseUrl: baseUrl,
    );

    return VideoDetail(
      id: target.id,
      sourceId: source.id,
      title: title,
      cover: rawCover != null && rawCover.isNotEmpty
          ? MediaResource(url: rawCover, headers: source.headers)
          : null,
      score: score,
      year: year,
      region: region,
      tags: tags,
      actors: actors,
      directors: directors,
      summary: summary,
      remarks: remarks,
      routes: routes,
      danmakuUrl: danmakuUrl,
    );
  }

  @override
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  }) async {
    final rawPlay = source.config['play'];
    if (rawPlay is! Map) {
      if (existing != null && existing.url.isNotEmpty) {
        return existing;
      }
      throw YspException(
        YspErrorCode.notFound,
        '该规则源未配置 play 解析规则且剧集无直链',
        sourceId: source.id,
      );
    }

    final rule = JsonHelpers.asMap(rawPlay);
    final baseUrl = JsonHelpers.asNullableString(source.config['baseUrl']);
    final reqCfg = JsonHelpers.asMap(rule['request']);

    final String responseText;
    if (reqCfg.isNotEmpty &&
        JsonHelpers.asString(reqCfg['url']).trim().isNotEmpty) {
      responseText = await _executeRequest(
        source,
        reqCfg,
        baseUrl: baseUrl,
        id: episodeId,
      );
    } else if (existing != null && existing.url.isNotEmpty) {
      responseText = await _executeRequest(
        source,
        {'url': existing.url, ...reqCfg},
        baseUrl: baseUrl,
        id: episodeId,
      );
    } else {
      throw YspException(
        YspErrorCode.schemaInvalid,
        'play 规则缺少 request.url',
        sourceId: source.id,
      );
    }

    final mode = _detectMode(rule['mode'], responseText);
    final fields = JsonHelpers.asMap(rule['fields']);
    final extractedUrl = _extractFieldString(
      mode,
      responseText,
      fields['url']?.toString(),
      baseUrl: baseUrl,
      resolveAsUrl: true,
    );

    final finalUrl =
        (extractedUrl != null && extractedUrl.isNotEmpty)
            ? extractedUrl
            : (existing?.url ?? '');
    if (finalUrl.isEmpty && rule['sniff'] is! Map) {
      throw YspException(
        YspErrorCode.parseError,
        '未能从目标响应中提取有效播放地址',
        sourceId: source.id,
      );
    }

    final ruleHeaders = JsonHelpers.asStringMap(rule['headers']);
    final mergedHeaders = <String, String>{
      ...source.headers,
      ...existing?.headers ?? const {},
    };
    ruleHeaders.forEach((k, v) {
      mergedHeaders[k] = UrlTemplate.render(
        v,
        baseUrl: baseUrl,
        id: episodeId,
        encodeValues: false,
      );
    });

    final quality = _extractFieldString(
          mode,
          responseText,
          fields['quality']?.toString(),
        ) ??
        existing?.quality;
    final danmakuUrl = _extractFieldString(
          mode,
          responseText,
          fields['danmakuUrl']?.toString(),
          baseUrl: baseUrl,
          resolveAsUrl: true,
        ) ??
        existing?.danmakuUrl;

    MediaDecryptSpec? streamDecrypt = existing?.decrypt;
    if (rule['streamDecrypt'] is Map) {
      streamDecrypt = MediaDecryptSpec.fromJson(
        JsonHelpers.asMap(rule['streamDecrypt']),
      );
    }

    return PlayableStream(
      url: finalUrl,
      format: UrlTemplate.inferStreamFormat(finalUrl),
      quality: quality,
      headers: mergedHeaders,
      danmakuUrl: danmakuUrl,
      decrypt: streamDecrypt,
      sniff: rule['sniff'] is Map
          ? SniffSpec.fromJson(JsonHelpers.asMap(rule['sniff']))
          : existing?.sniff,
    );
  }

  @override
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  ) async {
    return CreatorProfile(id: creatorId, name: creatorId);
  }

  Future<ContentPage> _executeListRule(
    SourceManifest source,
    Map<String, dynamic> rule, {
    required PageTarget target,
    String? keyword,
    required int page,
    required int pageSize,
    required Map<String, String> filters,
  }) async {
    final baseUrl = JsonHelpers.asNullableString(source.config['baseUrl']);
    final reqCfg = JsonHelpers.asMap(rule['request']);

    final responseText = await _executeRequest(
      source,
      reqCfg,
      baseUrl: baseUrl,
      id: target.id,
      type: target.type,
      page: page,
      pageSize: pageSize,
      keyword: keyword,
      filters: filters,
      extra: target.extra,
    );

    final mode = _detectMode(rule['mode'], responseText);
    final listExpr = JsonHelpers.asString(rule['list']).trim();
    final fields = JsonHelpers.asMap(rule['fields']);
    final itemDecrypt = source.config['imageDecrypt'] is Map
        ? MediaDecryptSpec.fromJson(
            JsonHelpers.asMap(source.config['imageDecrypt']),
          )
        : null;

    final items = <MediaItem>[];
    if (mode == 'json_path') {
      final decoded = _tryDecodeJson(responseText);
      if (decoded == null) {
        throw YspException(
          YspErrorCode.parseError,
          'Rule 期望 JSON 响应但解析失败',
          sourceId: source.id,
        );
      }
      final nodes = listExpr.isEmpty
          ? (decoded is List ? decoded : [decoded])
          : _readJsonPathValues(decoded, listExpr);
      for (final node in nodes) {
        final id = _extractFromNode(
          'json_path',
          node,
          fields['id']?.toString(),
        );
        final title = _extractFromNode(
          'json_path',
          node,
          fields['title']?.toString(),
        );
        if ((title == null || title.isEmpty) && (id == null || id.isEmpty)) {
          continue;
        }
        final coverUrl = _extractFromNode(
          'json_path',
          node,
          fields['cover']?.toString(),
          baseUrl: baseUrl,
          resolveAsUrl: true,
        );
        final playUrl = _extractFromNode(
          'json_path',
          node,
          fields['playUrl']?.toString(),
          baseUrl: baseUrl,
          resolveAsUrl: true,
        );
        final itemId = id?.isNotEmpty == true ? id! : title!;
        items.add(
          MediaItem(
            id: itemId,
            sourceId: source.id,
            title: title ?? itemId,
            subtitle: _extractFromNode(
              'json_path',
              node,
              fields['subtitle']?.toString(),
            ),
            summary: _extractFromNode(
              'json_path',
              node,
              fields['summary']?.toString(),
            ),
            cover: coverUrl != null && coverUrl.isNotEmpty
                ? MediaResource(
                    url: coverUrl,
                    headers: source.headers,
                    decrypt: itemDecrypt,
                  )
                : null,
            badge: _extractFromNode(
              'json_path',
              node,
              fields['badge']?.toString(),
            ),
            score: _extractFromNode(
              'json_path',
              node,
              fields['score']?.toString(),
            ),
            playStream: playUrl != null && playUrl.isNotEmpty
                ? PlayableStream(
                    url: playUrl,
                    format: UrlTemplate.inferStreamFormat(playUrl),
                    headers: source.headers,
                  )
                : null,
            detailTarget: PageTarget(
              type: 'detail',
              id: itemId,
              title: title ?? itemId,
            ),
          ),
        );
      }

      var hasMore = items.isNotEmpty && items.length >= pageSize;
      final hasMoreExpr = JsonHelpers.asNullableString(rule['hasMore']);
      if (hasMoreExpr != null) {
        final rawHasMore = _extractFromNode('json_path', decoded, hasMoreExpr);
        if (rawHasMore != null) {
          hasMore = JsonHelpers.asBool(rawHasMore, fallback: hasMore);
        }
      }
      int? nextPage = hasMore ? page + 1 : null;
      final nextPageExpr = JsonHelpers.asNullableString(rule['nextPage']);
      if (nextPageExpr != null) {
        final rawNext = _extractFromNode('json_path', decoded, nextPageExpr);
        final parsedNext = JsonHelpers.asNullableInt(rawNext);
        if (parsedNext != null) {
          nextPage = parsedNext;
          hasMore = parsedNext > page;
        }
      }

      return ContentPage(
        sections: [
          ContentSection(
            id: target.id.isEmpty ? 'rule_list' : target.id,
            title: target.title,
            layoutHint: parseLayoutHint(rule['layoutHint']),
            items: items,
          ),
        ],
        hasMore: hasMore,
        nextPage: nextPage,
      );
    }

    if (mode == 'html') {
      final doc = html_parser.parse(responseText);
      final elements = listExpr.isEmpty
          ? (doc.body != null ? [doc.body!] : const <dom.Element>[])
          : doc.querySelectorAll(listExpr);

      for (final el in elements) {
        final id = _extractFromHtmlElement(
          el,
          fields['id']?.toString(),
          baseUrl: baseUrl,
        );
        final title = _extractFromHtmlElement(
          el,
          fields['title']?.toString(),
          baseUrl: baseUrl,
        );
        if ((title == null || title.isEmpty) && (id == null || id.isEmpty)) {
          continue;
        }
        final coverUrl = _extractFromHtmlElement(
          el,
          fields['cover']?.toString(),
          baseUrl: baseUrl,
          resolveAsUrl: true,
        );
        final playUrl = _extractFromHtmlElement(
          el,
          fields['playUrl']?.toString(),
          baseUrl: baseUrl,
          resolveAsUrl: true,
        );
        final itemId = id?.isNotEmpty == true ? id! : title!;
        items.add(
          MediaItem(
            id: itemId,
            sourceId: source.id,
            title: title ?? itemId,
            subtitle: _extractFromHtmlElement(el, fields['subtitle']?.toString()),
            summary: _extractFromHtmlElement(el, fields['summary']?.toString()),
            cover: coverUrl != null && coverUrl.isNotEmpty
                ? MediaResource(
                    url: coverUrl,
                    headers: source.headers,
                    decrypt: itemDecrypt,
                  )
                : null,
            badge: _extractFromHtmlElement(el, fields['badge']?.toString()),
            score: _extractFromHtmlElement(el, fields['score']?.toString()),
            playStream: playUrl != null && playUrl.isNotEmpty
                ? PlayableStream(
                    url: playUrl,
                    format: UrlTemplate.inferStreamFormat(playUrl),
                    headers: source.headers,
                  )
                : null,
            detailTarget: PageTarget(
              type: 'detail',
              id: itemId,
              title: title ?? itemId,
            ),
          ),
        );
      }

      var hasMore = items.isNotEmpty;
      final hasMoreExpr = JsonHelpers.asNullableString(rule['hasMore']);
      if (hasMoreExpr != null && doc.documentElement != null) {
        final match = _extractFromHtmlElement(doc.documentElement!, hasMoreExpr);
        hasMore = match != null && match.isNotEmpty;
      }

      return ContentPage(
        sections: [
          ContentSection(
            id: target.id.isEmpty ? 'rule_html' : target.id,
            title: target.title,
            layoutHint: parseLayoutHint(rule['layoutHint']),
            items: items,
          ),
        ],
        hasMore: hasMore,
        nextPage: hasMore ? page + 1 : null,
      );
    }

    // Regex 列表模式
    if (listExpr.isNotEmpty) {
      final regex = RegExp(listExpr, multiLine: true, dotAll: true);
      for (final match in regex.allMatches(responseText)) {
        final id = _extractFromRegexMatch(match, fields['id']?.toString());
        final title = _extractFromRegexMatch(match, fields['title']?.toString());
        if ((title == null || title.isEmpty) && (id == null || id.isEmpty)) {
          continue;
        }
        final rawCover = _extractFromRegexMatch(
          match,
          fields['cover']?.toString(),
        );
        final coverUrl = rawCover != null
            ? UrlTemplate.resolveUrl(rawCover, baseUrl: baseUrl)
            : null;
        final itemId = id?.isNotEmpty == true ? id! : title!;
        items.add(
          MediaItem(
            id: itemId,
            sourceId: source.id,
            title: title ?? itemId,
            subtitle: _extractFromRegexMatch(
              match,
              fields['subtitle']?.toString(),
            ),
            cover: coverUrl != null && coverUrl.isNotEmpty
                ? MediaResource(
                    url: coverUrl,
                    headers: source.headers,
                    decrypt: itemDecrypt,
                  )
                : null,
            detailTarget: PageTarget(
              type: 'detail',
              id: itemId,
              title: title ?? itemId,
            ),
          ),
        );
      }
    }

    return ContentPage(
      sections: [
        ContentSection(
          id: target.id.isEmpty ? 'rule_regex' : target.id,
          title: target.title,
          layoutHint: parseLayoutHint(rule['layoutHint']),
          items: items,
        ),
      ],
      hasMore: items.length >= pageSize,
      nextPage: items.length >= pageSize ? page + 1 : null,
    );
  }

  List<PlayRoute> _extractDetailRoutes(
    SourceManifest source, {
    required String mode,
    required String responseText,
    required Map<String, dynamic> routesCfg,
    String? baseUrl,
  }) {
    if (routesCfg.isEmpty) return const [];

    final routeListExpr = JsonHelpers.asString(routesCfg['list']).trim();
    final routeNameExpr = routesCfg['name']?.toString();
    final epCfg = JsonHelpers.asMap(routesCfg['episodes']);
    final epListExpr = JsonHelpers.asString(epCfg['list']).trim();
    final epIdExpr = epCfg['id']?.toString();
    final epTitleExpr = epCfg['title']?.toString();
    final epUrlExpr = epCfg['url']?.toString();

    final routes = <PlayRoute>[];

    if (mode == 'json_path') {
      final decoded = _tryDecodeJson(responseText);
      if (decoded == null) return const [];

      final routeNodes = routeListExpr.isEmpty
          ? [decoded]
          : _readJsonPathValues(decoded, routeListExpr);
      for (var rIdx = 0; rIdx < routeNodes.length; rIdx++) {
        final rNode = routeNodes[rIdx];
        final routeName =
            _extractFromNode('json_path', rNode, routeNameExpr) ??
            '线路 ${rIdx + 1}';
        final epNodes = epListExpr.isEmpty
            ? (rNode is List ? rNode : const [])
            : _readJsonPathValues(rNode, epListExpr);
        final episodes = <EpisodeItem>[];
        for (var eIdx = 0; eIdx < epNodes.length; eIdx++) {
          final eNode = epNodes[eIdx];
          final epTitle =
              _extractFromNode('json_path', eNode, epTitleExpr) ??
              '第${eIdx + 1}集';
          final epUrl = _extractFromNode(
            'json_path',
            eNode,
            epUrlExpr,
            baseUrl: baseUrl,
            resolveAsUrl: true,
          );
          final epId =
              _extractFromNode('json_path', eNode, epIdExpr) ??
              (epUrl != null && epUrl.isNotEmpty ? epUrl : '${rIdx}_$eIdx');
          episodes.add(
            EpisodeItem(
              id: epId,
              title: epTitle,
              stream: epUrl != null && epUrl.isNotEmpty
                  ? PlayableStream(
                      url: epUrl,
                      format: UrlTemplate.inferStreamFormat(epUrl),
                      headers: source.headers,
                    )
                  : null,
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

    if (mode == 'html') {
      final doc = html_parser.parse(responseText);
      final routeEls = routeListExpr.isEmpty
          ? (doc.body != null ? [doc.body!] : const <dom.Element>[])
          : doc.querySelectorAll(routeListExpr);
      for (var rIdx = 0; rIdx < routeEls.length; rIdx++) {
        final rEl = routeEls[rIdx];
        final routeName =
            _extractFromHtmlElement(rEl, routeNameExpr) ?? '线路 ${rIdx + 1}';
        final epEls = epListExpr.isEmpty
            ? const <dom.Element>[]
            : rEl.querySelectorAll(epListExpr);
        final episodes = <EpisodeItem>[];
        for (var eIdx = 0; eIdx < epEls.length; eIdx++) {
          final eEl = epEls[eIdx];
          final epTitle =
              _extractFromHtmlElement(eEl, epTitleExpr) ?? '第${eIdx + 1}集';
          final epUrl = _extractFromHtmlElement(
            eEl,
            epUrlExpr,
            baseUrl: baseUrl,
            resolveAsUrl: true,
          );
          final epId =
              _extractFromHtmlElement(eEl, epIdExpr, baseUrl: baseUrl) ??
              (epUrl != null && epUrl.isNotEmpty ? epUrl : '${rIdx}_$eIdx');
          episodes.add(
            EpisodeItem(
              id: epId,
              title: epTitle,
              stream: epUrl != null && epUrl.isNotEmpty
                  ? PlayableStream(
                      url: epUrl,
                      format: UrlTemplate.inferStreamFormat(epUrl),
                      headers: source.headers,
                    )
                  : null,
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
    }

    return routes;
  }

  Future<String> _executeRequest(
    SourceManifest source,
    Map<String, dynamic> reqCfg, {
    String? baseUrl,
    String? id,
    String? type,
    int? page,
    int? pageSize,
    String? keyword,
    Map<String, String> filters = const {},
    Map<String, dynamic> extra = const {},
  }) async {
    final rawUrl = JsonHelpers.asString(reqCfg['url']).trim();
    if (rawUrl.isEmpty) {
      throw YspException(
        YspErrorCode.schemaInvalid,
        '规则 request.url 不能为空',
        sourceId: source.id,
      );
    }

    final renderedUrl = UrlTemplate.render(
      rawUrl,
      baseUrl: baseUrl,
      id: id,
      type: type,
      page: page,
      pageSize: pageSize,
      keyword: keyword,
      filters: filters,
      extra: extra,
      encodeValues: true,
    );
    final finalUrl = UrlTemplate.resolveUrl(renderedUrl, baseUrl: baseUrl);
    final method = JsonHelpers.asString(
      reqCfg['method'],
      fallback: 'GET',
    ).toUpperCase();

    final globalHeaders = JsonHelpers.asStringMap(source.config['headers']);
    final ruleHeaders = JsonHelpers.asStringMap(reqCfg['headers']);
    final mergedHeaders = <String, String>{
      'User-Agent': _context.defaultUserAgent,
      ...source.headers,
      ...globalHeaders,
    };
    ruleHeaders.forEach((k, v) {
      mergedHeaders[k] = UrlTemplate.render(
        v,
        baseUrl: baseUrl,
        id: id,
        type: type,
        page: page,
        pageSize: pageSize,
        keyword: keyword,
        filters: filters,
        extra: extra,
        encodeValues: false,
      );
    });

    dynamic bodyData;
    final rawBody = reqCfg['body'];
    if (rawBody != null) {
      if (rawBody is String) {
        bodyData = UrlTemplate.render(
          rawBody,
          baseUrl: baseUrl,
          id: id,
          type: type,
          page: page,
          pageSize: pageSize,
          keyword: keyword,
          filters: filters,
          extra: extra,
          encodeValues: false,
        );
      } else if (rawBody is Map || rawBody is List) {
        final encoded = jsonEncode(rawBody);
        final rendered = UrlTemplate.render(
          encoded,
          baseUrl: baseUrl,
          id: id,
          type: type,
          page: page,
          pageSize: pageSize,
          keyword: keyword,
          filters: filters,
          extra: extra,
          encodeValues: false,
        );
        bodyData = jsonDecode(rendered);
      }
    }

    _context.emitLog(
      source.id,
      SourceLogLevel.debug,
      'Rule $method 请求: $finalUrl',
    );

    final Uint8List rawBytes;
    try {
      final response = await _context.dio.request<List<int>>(
        finalUrl,
        data: bodyData,
        options: Options(
          method: method,
          headers: mergedHeaders,
          contentType: JsonHelpers.asNullableString(reqCfg['contentType']),
          responseType: ResponseType.bytes,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          'Rule 请求返回异常状态码: $status',
          sourceId: source.id,
        );
      }
      rawBytes = Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw YspException(
          YspErrorCode.networkTimeout,
          'Rule 请求超时',
          sourceId: source.id,
          cause: e,
        );
      }
      throw YspException(
        YspErrorCode.networkUnreachable,
        'Rule 请求网络异常: ${e.message ?? e.type.name}',
        sourceId: source.id,
        cause: e,
      );
    }

    // 响应加解密预处理
    if (reqCfg['decrypt'] is Map) {
      final spec = MediaDecryptSpec.fromJson(
        JsonHelpers.asMap(reqCfg['decrypt']),
      );
      if (spec.isEnabled) {
        var cipherBytes = rawBytes;
        final enc = JsonHelpers.asString(reqCfg['decryptEncoding']).toLowerCase();
        if (enc == 'base64') {
          final b64Text = utf8.decode(rawBytes, allowMalformed: true).trim();
          cipherBytes = Uint8List.fromList(
            base64Decode(base64.normalize(b64Text)),
          );
        }
        final decrypted = MediaDecryptor.decryptBytes(cipherBytes, spec);
        return utf8.decode(decrypted, allowMalformed: true);
      }
    }

    return utf8.decode(rawBytes, allowMalformed: true);
  }

  Map<String, dynamic> _selectSectionRule(
    Map<String, dynamic> cfg,
    PageTarget target,
  ) {
    final sectionsMap = cfg['sections'];
    if (sectionsMap is Map && sectionsMap[target.id] is Map) {
      return JsonHelpers.asMap(sectionsMap[target.id]);
    }
    if (target.type == 'category' && cfg['category'] is Map) {
      return JsonHelpers.asMap(cfg['category']);
    }
    if (cfg['home'] is Map) {
      return JsonHelpers.asMap(cfg['home']);
    }
    if (cfg['category'] is Map) {
      return JsonHelpers.asMap(cfg['category']);
    }
    return const {};
  }

  String _detectMode(Object? configuredMode, String responseText) {
    final raw = JsonHelpers.asString(configuredMode).trim().toLowerCase();
    if (raw == 'json_path' || raw == 'jsonpath' || raw == 'json') {
      return 'json_path';
    }
    if (raw == 'html' || raw == 'css') return 'html';
    if (raw == 'regex' || raw == 'regexp') return 'regex';

    final trimmed = responseText.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return 'json_path';
    }
    if (trimmed.startsWith('<')) return 'html';
    return 'regex';
  }

  String? _extractFieldString(
    String mode,
    String responseText,
    String? expr, {
    String? baseUrl,
    bool resolveAsUrl = false,
  }) {
    if (expr == null || expr.trim().isEmpty) return null;
    final trimmed = expr.trim();
    if (trimmed.startsWith('const:')) {
      return trimmed.substring('const:'.length);
    }
    if (mode == 'json_path') {
      final decoded = _tryDecodeJson(responseText);
      if (decoded == null) return null;
      return _extractFromNode(
        mode,
        decoded,
        expr,
        baseUrl: baseUrl,
        resolveAsUrl: resolveAsUrl,
      );
    }
    if (mode == 'html') {
      final doc = html_parser.parse(responseText);
      final root = doc.documentElement;
      if (root == null) return null;
      return _extractFromHtmlElement(
        root,
        expr,
        baseUrl: baseUrl,
        resolveAsUrl: resolveAsUrl,
      );
    }

    // Regex 提取
    final val = _extractRegexString(responseText, expr);
    if (val != null && resolveAsUrl) {
      return UrlTemplate.resolveUrl(val, baseUrl: baseUrl);
    }
    return val;
  }

  List<String> _extractFieldList(
    String mode,
    String responseText,
    String? expr,
  ) {
    if (expr == null || expr.trim().isEmpty) return const [];
    final cleanedExpr =
        expr.endsWith('[]') ? expr.substring(0, expr.length - 2).trim() : expr.trim();

    if (mode == 'json_path') {
      final decoded = _tryDecodeJson(responseText);
      if (decoded == null) return const [];
      final values = _readJsonPathValues(decoded, cleanedExpr);
      final out = <String>[];
      for (final v in values) {
        if (v is List) {
          out.addAll(JsonHelpers.asStringList(v));
        } else if (v != null) {
          final text = v.toString().trim();
          if (text.isNotEmpty) out.add(text);
        }
      }
      return out;
    }

    if (mode == 'html') {
      final doc = html_parser.parse(responseText);
      final root = doc.documentElement;
      if (root == null) return const [];
      final atIdx = cleanedExpr.lastIndexOf('@');
      final selector =
          atIdx >= 0 ? cleanedExpr.substring(0, atIdx).trim() : cleanedExpr;
      final attr =
          atIdx >= 0 ? cleanedExpr.substring(atIdx + 1).trim() : 'text';
      final els = selector.isEmpty ? [root] : root.querySelectorAll(selector);
      final out = <String>[];
      for (final el in els) {
        final v = _readHtmlAttr(el, attr)?.trim() ?? '';
        if (v.isNotEmpty) out.add(v);
      }
      return out;
    }

    return const [];
  }

  String? _extractFromNode(
    String mode,
    dynamic node,
    String? expr, {
    String? baseUrl,
    bool resolveAsUrl = false,
  }) {
    if (expr == null || expr.trim().isEmpty) return null;
    final trimmed = expr.trim();
    if (trimmed.startsWith('const:')) {
      return trimmed.substring('const:'.length);
    }

    for (final branch in trimmed.split('||')) {
      final candidate = branch.trim();
      if (candidate.isEmpty) continue;
      final pipeParts = candidate.split('##');
      final pathExpr = pipeParts.first.trim();

      String? extracted;
      if (pathExpr.startsWith('regex:')) {
        final pattern = pathExpr.substring('regex:'.length);
        extracted = _extractRegexString(jsonEncode(node), pattern);
      } else {
        final values = _readJsonPathValues(node, pathExpr);
        for (final v in values) {
          if (v != null && v.toString().trim().isNotEmpty) {
            extracted = v.toString().trim();
            break;
          }
        }
      }

      if (extracted != null && pipeParts.length >= 2) {
        extracted = _applyRegexPipe(extracted, pipeParts);
      }
      if (extracted != null && extracted.isNotEmpty) {
        return resolveAsUrl
            ? UrlTemplate.resolveUrl(extracted, baseUrl: baseUrl)
            : extracted;
      }
    }
    return null;
  }

  String? _extractFromHtmlElement(
    dom.Element el,
    String? expr, {
    String? baseUrl,
    bool resolveAsUrl = false,
  }) {
    if (expr == null || expr.trim().isEmpty) return null;
    final trimmed = expr.trim();
    if (trimmed.startsWith('const:')) {
      return trimmed.substring('const:'.length);
    }

    for (final branch in trimmed.split('||')) {
      final candidate = branch.trim();
      if (candidate.isEmpty) continue;
      final pipeParts = candidate.split('##');
      final selectorExpr = pipeParts.first.trim();

      final atIdx = selectorExpr.lastIndexOf('@');
      final selector =
          atIdx >= 0 ? selectorExpr.substring(0, atIdx).trim() : selectorExpr;
      final attr =
          atIdx >= 0 ? selectorExpr.substring(atIdx + 1).trim() : 'text';

      final targetEl = selector.isEmpty ? el : el.querySelector(selector);
      if (targetEl == null) continue;

      var value = _readHtmlAttr(targetEl, attr)?.trim();
      if (value != null && pipeParts.length >= 2) {
        value = _applyRegexPipe(value, pipeParts);
      }
      if (value != null && value.isNotEmpty) {
        return resolveAsUrl
            ? UrlTemplate.resolveUrl(value, baseUrl: baseUrl)
            : value;
      }
    }
    return null;
  }

  String? _readHtmlAttr(dom.Element el, String attr) {
    final lower = attr.toLowerCase();
    if (lower == 'text') return el.text;
    if (lower == 'html') return el.innerHtml;
    if (lower == 'outerhtml') return el.outerHtml;
    return el.attributes[attr] ?? el.attributes[lower];
  }

  String? _extractFromRegexMatch(RegExpMatch match, String? expr) {
    if (expr == null || expr.trim().isEmpty) return null;
    final trimmed = expr.trim();
    if (trimmed.startsWith('const:')) {
      return trimmed.substring('const:'.length);
    }
    if (trimmed.startsWith(r'$')) {
      final groupIndex = int.tryParse(trimmed.substring(1));
      if (groupIndex != null && groupIndex <= match.groupCount) {
        return match.group(groupIndex)?.trim();
      }
    }
    final segment = match.group(0) ?? '';
    return _extractRegexString(segment, trimmed);
  }

  String? _extractRegexString(String text, String pattern) {
    try {
      final pipeParts = pattern.split('##');
      final regex = RegExp(pipeParts.first, multiLine: true, dotAll: true);
      final m = regex.firstMatch(text);
      if (m == null) return null;
      final groupIdx =
          pipeParts.length >= 2 ? (int.tryParse(pipeParts[1]) ?? 1) : 1;
      if (groupIdx <= m.groupCount) {
        return m.group(groupIdx)?.trim();
      }
      return m.group(0)?.trim();
    } on FormatException {
      return null;
    }
  }

  String? _applyRegexPipe(String input, List<String> pipeParts) {
    final pattern = pipeParts[1];
    final groupIndex =
        pipeParts.length >= 3 ? (int.tryParse(pipeParts[2]) ?? 1) : 1;
    try {
      final m = RegExp(pattern).firstMatch(input);
      if (m == null) return null;
      if (groupIndex <= m.groupCount) return m.group(groupIndex)?.trim();
      return m.group(0)?.trim();
    } on FormatException {
      return input;
    }
  }

  List<Object?> _readJsonPathValues(dynamic doc, String expr) {
    final trimmed = expr.trim();
    if (!trimmed.startsWith(r'$')) {
      if (doc is Map && doc.containsKey(trimmed)) {
        return [doc[trimmed]];
      }
      return const [];
    }
    try {
      return JsonPath(trimmed).readValues(doc).toList(growable: false);
    } on FormatException {
      return const [];
    }
  }

  dynamic _tryDecodeJson(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  List<FilterGroup> _parseFilters(Object? rawFilters) {
    if (rawFilters is! List) return const [];
    final out = <FilterGroup>[];
    for (final item in rawFilters) {
      if (item is Map) {
        out.add(FilterGroup.fromJson(JsonHelpers.asMap(item)));
      }
    }
    return out;
  }
}
