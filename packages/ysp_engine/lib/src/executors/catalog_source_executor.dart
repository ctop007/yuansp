import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../contracts/source_execution_service.dart';
import '../utils/m3u_parser.dart';
import '../utils/url_template.dart';
import 'source_executor.dart';

class _CachedCatalogData {
  _CachedCatalogData({
    required this.rawConfig,
    this.m3uPlaylist,
    required this.expiresAt,
  });

  final Map<String, dynamic> rawConfig;
  final M3uPlaylist? m3uPlaylist;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// 静态/远程 JSON 片单与 M3U 播放列表执行器（零代码、开箱即用）。
class CatalogSourceExecutor extends SourceExecutor {
  CatalogSourceExecutor(this._context);

  final SourceExecutionContext _context;
  final Map<String, _CachedCatalogData> _cache = {};

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    final data = await _resolveCatalogData(source);
    if (data.m3uPlaylist != null) {
      return _buildM3uTabs(data.m3uPlaylist!);
    }

    final cfg = data.rawConfig;
    final globalFilters = _parseFilters(cfg['filters']);
    final rawTabs = cfg['tabs'];
    if (rawTabs is List && rawTabs.isNotEmpty) {
      final tabs = <CategoryTab>[];
      for (var i = 0; i < rawTabs.length; i++) {
        final rawTab = rawTabs[i];
        if (rawTab is! Map) continue;
        final tabMap = JsonHelpers.asMap(rawTab);
        final parsed = CategoryTab.fromJson(tabMap);
        final tabId = parsed.id.isNotEmpty ? parsed.id : 'tab_$i';
        final tabTitle = parsed.title.isNotEmpty ? parsed.title : '分类 ${i + 1}';
        tabs.add(
          CategoryTab(
            id: tabId,
            title: tabTitle,
            target: tabMap['target'] is Map
                ? parsed.target
                : PageTarget(type: 'category', id: tabId, title: tabTitle),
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
        title: '全部片单',
        target: const PageTarget(type: 'home', id: 'home', title: '全部片单'),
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
    final data = await _resolveCatalogData(source);
    if (data.m3uPlaylist != null) {
      return _buildM3uPage(
        source,
        data.m3uPlaylist!,
        groupId: target.id,
        filters: filters,
        page: page,
        pageSize: pageSize,
      );
    }

    final cfg = data.rawConfig;
    final sections = _extractSectionsForTarget(source, cfg, target);
    final filteredSections = _applyFiltersToSections(sections, filters);
    return _paginateSections(
      filteredSections,
      page: page,
      pageSize: pageSize,
      filters: _parseFilters(cfg['filters']),
    );
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    final q = keyword.trim().toLowerCase();
    final data = await _resolveCatalogData(source);

    if (data.m3uPlaylist != null) {
      final matched = data.m3uPlaylist!.channels.where((ch) {
        if (q.isEmpty) return true;
        return ch.title.toLowerCase().contains(q) ||
            ch.group.toLowerCase().contains(q) ||
            (ch.tvgName?.toLowerCase().contains(q) ?? false);
      }).toList();

      final items = matched.map((ch) => _channelToMediaItem(source, ch)).toList();
      return _paginateItems(
        items,
        sectionId: 'search_m3u',
        sectionTitle: '匹配频道 (${items.length})',
        layoutHint: LayoutHint.landscapeGrid,
        page: page,
        pageSize: 30,
      );
    }

    final allItems = _collectAllCatalogItems(source, data.rawConfig);
    final deduped = <String, MediaItem>{};
    for (final item in allItems) {
      if (q.isEmpty ||
          item.title.toLowerCase().contains(q) ||
          (item.subtitle?.toLowerCase().contains(q) ?? false) ||
          (item.summary?.toLowerCase().contains(q) ?? false) ||
          item.tags.any((t) => (t.title ?? t.id).toLowerCase().contains(q))) {
        deduped[item.id] = item;
      }
    }

    final matchedList = _filterItems(deduped.values.toList(), filters);
    return _paginateItems(
      matchedList,
      sectionId: 'search_catalog',
      sectionTitle: '搜索结果 (${matchedList.length})',
      layoutHint: LayoutHint.posterGrid,
      page: page,
      pageSize: 30,
    );
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final data = await _resolveCatalogData(source);

    if (data.m3uPlaylist != null) {
      final match = data.m3uPlaylist!.channels.where((c) => c.id == target.id);
      if (match.isEmpty) {
        throw YspException(
          YspErrorCode.notFound,
          '未找到频道 ${target.id}',
          sourceId: source.id,
        );
      }
      final ch = match.first;
      final stream = PlayableStream(
        url: ch.url,
        format: UrlTemplate.inferStreamFormat(ch.url),
        headers: ch.headers,
      );
      return VideoDetail(
        id: ch.id,
        sourceId: source.id,
        title: ch.title,
        cover: ch.logo != null ? MediaResource(url: ch.logo!) : null,
        tags: [ch.group],
        remarks: ch.group,
        routes: [
          PlayRoute(
            id: 'live',
            name: '直播流',
            episodes: [
              EpisodeItem(id: ch.id, title: ch.title, stream: stream),
            ],
          ),
        ],
      );
    }

    final rawDetails = data.rawConfig['details'];
    if (rawDetails is Map && rawDetails[target.id] is Map) {
      final detailMap = JsonHelpers.asMap(rawDetails[target.id]);
      final detail = VideoDetail.fromJson(
        detailMap,
        fallbackSourceId: source.id,
      );
      if (detail.danmakuUrl == null &&
          detailMap['danmaku'] is List &&
          (detailMap['danmaku'] as List).isNotEmpty) {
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
          routes: detail.routes,
          recommendations: detail.recommendations,
          danmakuUrl: 'inline://${target.id}',
        );
      }
      return detail;
    }

    // 若未配置独立 details 字典，自动从条目的基础信息合成详情页
    final allItems = _collectAllCatalogItems(source, data.rawConfig);
    final found = allItems.where((item) => item.id == target.id).toList();
    if (found.isEmpty) {
      throw YspException(
        YspErrorCode.notFound,
        '未在片单中找到目标条目: ${target.id}',
        sourceId: source.id,
      );
    }

    final item = found.first;
    final routes = <PlayRoute>[];
    if (item.playStream != null) {
      routes.add(
        PlayRoute(
          id: 'default',
          name: '默认线路',
          episodes: [
            EpisodeItem(
              id: item.id,
              title: item.title.isNotEmpty ? item.title : '正片',
              stream: item.playStream,
            ),
          ],
        ),
      );
    }

    return VideoDetail(
      id: item.id,
      sourceId: source.id,
      title: item.title,
      cover: item.cover,
      score: item.score,
      tags: item.tags.map((t) => t.title ?? t.id).toList(),
      summary: item.summary ?? item.subtitle ?? '',
      remarks: item.badge ?? item.subtitle,
      routes: routes,
      danmakuUrl: item.playStream?.danmakuUrl,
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

    final data = await _resolveCatalogData(source);
    if (data.m3uPlaylist != null) {
      for (final ch in data.m3uPlaylist!.channels) {
        if (ch.id == episodeId) {
          return PlayableStream(
            url: ch.url,
            format: UrlTemplate.inferStreamFormat(ch.url),
            headers: ch.headers,
          );
        }
      }
    }

    final rawDetails = data.rawConfig['details'];
    if (rawDetails is Map) {
      for (final detailVal in rawDetails.values) {
        if (detailVal is! Map) continue;
        final detail = VideoDetail.fromJson(
          JsonHelpers.asMap(detailVal),
          fallbackSourceId: source.id,
        );
        for (final route in detail.routes) {
          for (final ep in route.episodes) {
            if (ep.id == episodeId && ep.stream != null) {
              return ep.stream!;
            }
          }
        }
      }
    }

    final items = _collectAllCatalogItems(source, data.rawConfig);
    for (final item in items) {
      if (item.id == episodeId && item.playStream != null) {
        return item.playStream!;
      }
    }

    throw YspException(
      YspErrorCode.notFound,
      '无法解析剧集 $episodeId 的播放地址',
      sourceId: source.id,
    );
  }

  @override
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  ) async {
    final data = await _resolveCatalogData(source);
    final rawCreators = data.rawConfig['creators'];
    if (rawCreators is Map && rawCreators[creatorId] is Map) {
      return CreatorProfile.fromJson(JsonHelpers.asMap(rawCreators[creatorId]));
    }
    return CreatorProfile(id: creatorId, name: creatorId);
  }

  @override
  Future<void> clearSourceCache(String sourceId) async {
    _cache.remove(sourceId);
  }

  Future<_CachedCatalogData> _resolveCatalogData(SourceManifest source) async {
    final cached = _cache[source.id];
    if (cached != null && !cached.isExpired) {
      return cached;
    }

    final cfg = source.config;
    final inlineM3u = JsonHelpers.asNullableString(cfg['m3uContent']);
    if (inlineM3u != null) {
      final playlist = M3uParser.parse(inlineM3u);
      final data = _CachedCatalogData(
        rawConfig: cfg,
        m3uPlaylist: playlist,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      _cache[source.id] = data;
      return data;
    }

    final m3uUrl = JsonHelpers.asNullableString(cfg['m3uUrl']);
    if (m3uUrl != null) {
      _context.emitLog(
        source.id,
        SourceLogLevel.info,
        '拉取远程 M3U 片单: $m3uUrl',
      );
      final rawText = await _fetchText(source, m3uUrl);
      final playlist = M3uParser.parse(rawText, baseUrl: m3uUrl);
      final data = _CachedCatalogData(
        rawConfig: cfg,
        m3uPlaylist: playlist,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      _cache[source.id] = data;
      return data;
    }

    final catalogUrl = JsonHelpers.asNullableString(cfg['catalogUrl']);
    if (catalogUrl != null) {
      _context.emitLog(
        source.id,
        SourceLogLevel.info,
        '拉取远程 JSON 片单: $catalogUrl',
      );
      final rawText = await _fetchText(source, catalogUrl);
      if (M3uParser.looksLikeM3u(rawText)) {
        final playlist = M3uParser.parse(rawText, baseUrl: catalogUrl);
        final data = _CachedCatalogData(
          rawConfig: cfg,
          m3uPlaylist: playlist,
          expiresAt: DateTime.now().add(const Duration(minutes: 5)),
        );
        _cache[source.id] = data;
        return data;
      }
      final dynamic decoded;
      try {
        decoded = jsonDecode(rawText);
      } on FormatException catch (e) {
        throw YspException(
          YspErrorCode.parseError,
          '远程片单 JSON 解析失败: ${e.message}',
          sourceId: source.id,
          cause: e,
        );
      }
      final merged = <String, dynamic>{
        ...cfg,
        if (decoded is Map) ...JsonHelpers.asMap(decoded),
        if (decoded is List) 'items': decoded,
      };
      final data = _CachedCatalogData(
        rawConfig: merged,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      _cache[source.id] = data;
      return data;
    }

    return _CachedCatalogData(
      rawConfig: cfg,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  Future<String> _fetchText(SourceManifest source, String url) async {
    try {
      final response = await _context.dio.get<String>(
        url,
        options: Options(
          headers: {
            'User-Agent': _context.defaultUserAgent,
            ...source.headers,
          },
          responseType: ResponseType.plain,
        ),
      );
      final code = response.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          '拉取远程片单失败，HTTP 状态码: $code',
          sourceId: source.id,
        );
      }
      return response.data ?? '';
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw YspException(
          YspErrorCode.networkTimeout,
          '拉取远程片单超时',
          sourceId: source.id,
          cause: e,
        );
      }
      throw YspException(
        YspErrorCode.networkUnreachable,
        '拉取远程片单网络异常: ${e.message ?? e.type.name}',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  List<CategoryTab> _buildM3uTabs(M3uPlaylist playlist) {
    final groupFilter = FilterGroup(
      key: 'group',
      label: '分组',
      defaultValue: 'all',
      options: [
        const FilterOption(label: '全部', value: 'all'),
        ...playlist.groups.map((g) => FilterOption(label: g, value: g)),
      ],
    );
    final tabs = <CategoryTab>[
      CategoryTab(
        id: 'all',
        title: '全部频道',
        target: const PageTarget(type: 'home', id: 'all', title: '全部频道'),
        filters: [groupFilter],
        layoutHint: LayoutHint.landscapeGrid,
      ),
    ];
    for (final grp in playlist.groups) {
      tabs.add(
        CategoryTab(
          id: grp,
          title: grp,
          target: PageTarget(type: 'category', id: grp, title: grp),
          layoutHint: LayoutHint.landscapeGrid,
        ),
      );
    }
    return tabs;
  }

  ContentPage _buildM3uPage(
    SourceManifest source,
    M3uPlaylist playlist, {
    required String groupId,
    required Map<String, String> filters,
    required int page,
    required int pageSize,
  }) {
    final effectiveGroup = filters['group']?.isNotEmpty == true
        ? filters['group']!
        : groupId;
    final filtered = playlist.channels.where((ch) {
      if (effectiveGroup.isEmpty ||
          effectiveGroup == 'all' ||
          effectiveGroup == 'home') {
        return true;
      }
      return ch.group == effectiveGroup;
    }).toList();

    final items = filtered.map((ch) => _channelToMediaItem(source, ch)).toList();
    return _paginateItems(
      items,
      sectionId: effectiveGroup.isEmpty ? 'all' : effectiveGroup,
      sectionTitle:
          (effectiveGroup.isEmpty || effectiveGroup == 'all' || effectiveGroup == 'home')
              ? playlist.title
              : effectiveGroup,
      layoutHint: LayoutHint.landscapeGrid,
      page: page,
      pageSize: pageSize,
    );
  }

  MediaItem _channelToMediaItem(SourceManifest source, M3uChannel ch) {
    return MediaItem(
      id: ch.id,
      sourceId: source.id,
      title: ch.title,
      subtitle: ch.group,
      cover: ch.logo != null ? MediaResource(url: ch.logo!) : null,
      badge: '直播',
      playStream: PlayableStream(
        url: ch.url,
        format: UrlTemplate.inferStreamFormat(ch.url),
        headers: ch.headers,
      ),
      detailTarget: PageTarget(type: 'detail', id: ch.id, title: ch.title),
      canDownload: false,
      extra: {'group': ch.group},
    );
  }

  List<ContentSection> _extractSectionsForTarget(
    SourceManifest source,
    Map<String, dynamic> cfg,
    PageTarget target,
  ) {
    // 1. 创作者作品主页：聚合全量去重条目并按 creatorId 精确筛选
    if (target.type == 'creator') {
      final creatorId = target.id.trim();
      final matched = _collectAllCatalogItems(source, cfg)
          .where((item) => item.creatorId == creatorId)
          .toList();
      if (matched.isNotEmpty) {
        return [
          ContentSection(
            id: 'creator_$creatorId',
            title: target.title ?? '作品列表 (${matched.length})',
            layoutHint: LayoutHint.posterGrid,
            items: matched,
          ),
        ];
      }
      return const [];
    }

    // 2. 标签/专题聚合：优先读取 pages[target.id]，否则按标签 id/title 过滤全量条目
    final rawPages = cfg['pages'];
    if (target.type == 'tag') {
      if (rawPages is Map && rawPages[target.id] is Map) {
        final tagSections = _parseSectionsOrItems(
          source,
          JsonHelpers.asMap(rawPages[target.id]),
        );
        if (tagSections.isNotEmpty) return tagSections;
      }
      final q = target.id.trim().toLowerCase();
      final qTitle = (target.title ?? '').trim().toLowerCase();
      final matched = _collectAllCatalogItems(source, cfg).where((item) {
        return item.tags.any((t) {
          final tid = t.id.toLowerCase();
          final tTitle = (t.title ?? '').toLowerCase();
          return tid == q ||
              (qTitle.isNotEmpty &&
                  (tTitle == qTitle || tTitle.contains(qTitle))) ||
              tid == q.replaceFirst('#', '');
        });
      }).toList();
      if (matched.isNotEmpty) {
        return [
          ContentSection(
            id: 'tag_${target.id}',
            title: target.title ?? target.id,
            layoutHint: LayoutHint.posterGrid,
            items: matched,
          ),
        ];
      }
      return const [];
    }

    // 3. 常规分类与首页：同时兼容顶层 sections、tabs[i] 内置区与 pages[target.id]
    final rawTabs = cfg['tabs'];
    final firstTabId = (rawTabs is List &&
            rawTabs.isNotEmpty &&
            rawTabs.first is Map)
        ? JsonHelpers.asString(JsonHelpers.asMap(rawTabs.first)['id'])
        : '';

    final pageSections = <ContentSection>[];
    if (rawPages is Map && rawPages[target.id] is Map) {
      pageSections.addAll(
        _parseSectionsOrItems(source, JsonHelpers.asMap(rawPages[target.id])),
      );
    }

    if (rawTabs is List &&
        target.id.isNotEmpty &&
        target.id != 'home' &&
        target.id != 'all') {
      for (final rawTab in rawTabs) {
        if (rawTab is! Map) continue;
        final tabMap = JsonHelpers.asMap(rawTab);
        final tabId = JsonHelpers.asString(tabMap['id']);
        if (tabId == target.id) {
          final tabSections = _parseSectionsOrItems(source, tabMap);
          if (tabSections.isNotEmpty) {
            pageSections.addAll(tabSections);
          }
          break;
        }
      }
    }

    final rootSections = _parseSectionsOrItems(source, cfg);
    final isInitialHomeTarget = target.id.isEmpty ||
        target.id == 'home' ||
        target.id == 'all' ||
        (firstTabId.isNotEmpty && target.id == firstTabId);

    // 首页首屏合并顶层焦点轮播/推荐区与首 Tab 页面分区，并按 section id 去重
    if (isInitialHomeTarget && rootSections.isNotEmpty) {
      final merged = <ContentSection>[];
      final seenSecIds = <String>{};
      for (final sec in [...rootSections, ...pageSections]) {
        if (seenSecIds.add(sec.id)) {
          merged.add(sec);
        }
      }
      return merged;
    }

    if (pageSections.isNotEmpty) return pageSections;
    if (rootSections.isNotEmpty) return rootSections;

    if (rawTabs is List && rawTabs.isNotEmpty && rawTabs.first is Map) {
      return _parseSectionsOrItems(source, JsonHelpers.asMap(rawTabs.first));
    }
    return const [];
  }

  List<ContentSection> _parseSectionsOrItems(
    SourceManifest source,
    Map<String, dynamic> container,
  ) {
    final sections = <ContentSection>[];
    final rawSections = container['sections'];
    if (rawSections is List) {
      for (final sec in rawSections) {
        if (sec is Map) {
          sections.add(
            ContentSection.fromJson(
              JsonHelpers.asMap(sec),
              fallbackSourceId: source.id,
            ),
          );
        }
      }
    }

    final rawItems = container['items'];
    if (rawItems is List) {
      final items = <MediaItem>[];
      for (final raw in rawItems) {
        if (raw is Map) {
          items.add(
            MediaItem.fromJson(
              JsonHelpers.asMap(raw),
              fallbackSourceId: source.id,
            ),
          );
        }
      }
      if (items.isNotEmpty) {
        sections.add(
          ContentSection(
            id: JsonHelpers.asString(container['id'], fallback: 'default'),
            title: JsonHelpers.asNullableString(container['title']),
            layoutHint: parseLayoutHint(container['layoutHint']),
            items: items,
          ),
        );
      }
    }
    return sections;
  }

  List<MediaItem> _collectAllCatalogItems(
    SourceManifest source,
    Map<String, dynamic> cfg,
  ) {
    final deduped = <String, MediaItem>{};
    void addAllFromSections(List<ContentSection> sections) {
      for (final sec in sections) {
        for (final item in sec.items) {
          final key = '${item.id}_${item.isShortVideo}';
          deduped.putIfAbsent(key, () => item);
        }
      }
    }

    addAllFromSections(_parseSectionsOrItems(source, cfg));
    final rawTabs = cfg['tabs'];
    if (rawTabs is List) {
      for (final tab in rawTabs) {
        if (tab is Map) {
          addAllFromSections(
            _parseSectionsOrItems(source, JsonHelpers.asMap(tab)),
          );
        }
      }
    }
    final rawPages = cfg['pages'];
    if (rawPages is Map) {
      for (final pageVal in rawPages.values) {
        if (pageVal is Map) {
          addAllFromSections(
            _parseSectionsOrItems(source, JsonHelpers.asMap(pageVal)),
          );
        }
      }
    }
    return deduped.values.toList(growable: false);
  }

  List<ContentSection> _applyFiltersToSections(
    List<ContentSection> sections,
    Map<String, String> filters,
  ) {
    if (filters.isEmpty) return sections;
    return sections
        .map(
          (sec) => ContentSection(
            id: sec.id,
            title: sec.title,
            layoutHint: sec.layoutHint,
            moreTarget: sec.moreTarget,
            items: _filterItems(sec.items, filters),
            cacheTtlSec: sec.cacheTtlSec,
          ),
        )
        .where((sec) => sec.items.isNotEmpty)
        .toList();
  }

  List<MediaItem> _filterItems(
    List<MediaItem> items,
    Map<String, String> filters,
  ) {
    if (filters.isEmpty) return items;
    final activeFilters = Map<String, String>.from(filters)
      ..removeWhere((_, v) => v.trim().isEmpty || v == 'all');
    final sortBy = activeFilters.remove('sort')?.toLowerCase();

    final filtered = items.where((item) {
      for (final entry in activeFilters.entries) {
        final key = entry.key;
        final val = entry.value.trim().toLowerCase();
        final extraVal = item.extra[key]?.toString().toLowerCase();
        final tagMatch = item.tags.any(
          (t) =>
              t.id.toLowerCase() == val ||
              (t.title?.toLowerCase().contains(val) ?? false),
        );
        final subMatch = item.subtitle?.toLowerCase().contains(val) ?? false;
        final badgeMatch = item.badge?.toLowerCase().contains(val) ?? false;
        final dateMatch = item.updatedAt?.toLowerCase().contains(val) ?? false;
        final streamMatch = (key == 'format') &&
            ((item.playStream?.format.name.toLowerCase() == val) ||
                (item.playStream?.url.toLowerCase().contains(val) ?? false) ||
                badgeMatch);
        if (extraVal != val &&
            !tagMatch &&
            !subMatch &&
            !badgeMatch &&
            !dateMatch &&
            !streamMatch) {
          return false;
        }
      }
      return true;
    }).toList();

    if (sortBy == 'duration') {
      filtered.sort(
        (a, b) => (a.durationSec ?? 0).compareTo(b.durationSec ?? 0),
      );
    } else if (sortBy == 'new') {
      filtered.sort(
        (a, b) => (b.updatedAt ?? '').compareTo(a.updatedAt ?? ''),
      );
    }
    return filtered;
  }

  ContentPage _paginateSections(
    List<ContentSection> sections, {
    required int page,
    required int pageSize,
    List<FilterGroup> filters = const [],
  }) {
    if (sections.isEmpty) {
      return ContentPage(filters: filters);
    }

    // 多个分区时保持分区结构并对单区过多条目执行分页切片
    final allCount = sections.fold<int>(0, (sum, s) => sum + s.items.length);
    if (sections.length == 1) {
      final sec = sections.first;
      return _paginateItems(
        sec.items,
        sectionId: sec.id,
        sectionTitle: sec.title,
        layoutHint: sec.layoutHint,
        page: page,
        pageSize: pageSize,
        filters: filters,
      );
    }

    if (page > 1 && allCount <= pageSize) {
      return ContentPage(sections: const [], hasMore: false, filters: filters);
    }
    return ContentPage(
      sections: sections,
      hasMore: false,
      filters: filters,
    );
  }

  ContentPage _paginateItems(
    List<MediaItem> items, {
    required String sectionId,
    String? sectionTitle,
    required LayoutHint layoutHint,
    required int page,
    required int pageSize,
    List<FilterGroup> filters = const [],
  }) {
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 30 : pageSize;
    final start = (safePage - 1) * safeSize;
    if (start >= items.length) {
      return ContentPage(sections: const [], hasMore: false, filters: filters);
    }
    final end =
        start + safeSize > items.length ? items.length : start + safeSize;
    final slice = items.sublist(start, end);
    final hasMore = end < items.length;
    return ContentPage(
      sections: [
        ContentSection(
          id: sectionId,
          title: sectionTitle,
          layoutHint: layoutHint,
          items: slice,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? safePage + 1 : null,
      filters: filters,
    );
  }

  List<FilterGroup> _parseFilters(Object? rawFilters) {
    if (rawFilters is! List) return const [];
    final result = <FilterGroup>[];
    for (final item in rawFilters) {
      if (item is Map) {
        result.add(FilterGroup.fromJson(JsonHelpers.asMap(item)));
      }
    }
    return result;
  }
}
