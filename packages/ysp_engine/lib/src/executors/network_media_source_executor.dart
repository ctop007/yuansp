import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../contracts/source_execution_service.dart';
import '../utils/url_template.dart';
import 'source_executor.dart';

/// 正规私有云与局域网多媒体协议执行器：
/// 原生支持 WebDAV（群晖 / 飞牛 / 极空间 / Alist）、Emby、Jellyfin、Plex、FTP 及 SMB 伴生网关。
class NetworkMediaSourceExecutor extends SourceExecutor {
  NetworkMediaSourceExecutor(this._context);

  final SourceExecutionContext _context;

  /// 受支持的正规网络媒体协议集合。
  static const Set<String> supportedProtocols = {
    'webdav',
    'smb',
    'ftp',
    'emby',
    'jellyfin',
    'plex',
  };

  static const Set<String> _videoExtensions = {
    '.mp4',
    '.mkv',
    '.mov',
    '.m3u8',
    '.ts',
    '.webm',
    '.flv',
    '.avi',
    '.m4v',
    '.wmv',
    '.3gp',
  };

  /// 判断当前源是否应路由至此网络媒体协议执行器。
  static bool handlesSource(SourceManifest source) {
    if (source.engineType != SourceEngineType.catalog) return false;
    final proto = _protocolOf(source);
    return supportedProtocols.contains(proto);
  }

  static String _protocolOf(SourceManifest source) {
    return source.config['protocol']?.toString().trim().toLowerCase() ?? '';
  }

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    final proto = _protocolOf(source);
    return switch (proto) {
      'webdav' => _loadWebDavTabs(source),
      'emby' || 'jellyfin' => _loadEmbyTabs(source),
      'plex' => _loadPlexTabs(source),
      'ftp' => _loadFtpTabs(source),
      'smb' => _loadSmbTabs(source),
      _ => throw YspException(
        YspErrorCode.parseError,
        '不支持的网络协议：$proto',
        sourceId: source.id,
      ),
    };
  }

  @override
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  }) async {
    final proto = _protocolOf(source);
    return switch (proto) {
      'webdav' => _loadWebDavPage(
        source,
        target,
        page: page,
        pageSize: pageSize,
      ),
      'emby' || 'jellyfin' => _loadEmbyPage(
        source,
        target,
        page: page,
        pageSize: pageSize,
      ),
      'plex' => _loadPlexPage(
        source,
        target,
        page: page,
        pageSize: pageSize,
      ),
      'ftp' => _loadFtpPage(source, target, page: page, pageSize: pageSize),
      'smb' => _loadSmbPage(source, target, page: page, pageSize: pageSize),
      _ => const ContentPage(),
    };
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    final proto = _protocolOf(source);
    final q = keyword.trim();
    if (q.isEmpty) {
      return loadSectionPage(
        source,
        const PageTarget(type: 'home', id: ''),
        page: page,
      );
    }

    return switch (proto) {
      'webdav' => _searchWebDav(source, q, page: page),
      'emby' || 'jellyfin' => _searchEmby(source, q, page: page),
      'plex' => _searchPlex(source, q, page: page),
      'ftp' => _searchFtp(source, q, page: page),
      'smb' => _searchSmb(source, q, page: page),
      _ => const ContentPage(),
    };
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final proto = _protocolOf(source);
    if (proto == 'emby' || proto == 'jellyfin') {
      return _loadEmbyDetail(source, target);
    }
    return VideoDetail(
      id: target.id,
      sourceId: source.id,
      title: target.title ?? target.id,
      routes: [
        PlayRoute(
          id: 'direct',
          name: proto.toUpperCase(),
          episodes: [
            EpisodeItem(
              id: target.id,
              title: target.title ?? '正片',
              stream: await resolvePlayStream(source, episodeId: target.id),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  }) async {
    if (existing != null && existing.url.trim().isNotEmpty) {
      return existing;
    }
    final proto = _protocolOf(source);
    if (proto == 'webdav' || proto == 'smb') {
      final headers = _buildBasicAuthHeaders(source);
      return PlayableStream(
        url: episodeId,
        format: UrlTemplate.inferStreamFormat(episodeId),
        headers: headers,
      );
    }
    return PlayableStream(
      url: episodeId,
      format: UrlTemplate.inferStreamFormat(episodeId),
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
    await _context.clearKv(sourceId);
  }

  // ==================== 1. WebDAV 协议实现 ====================

  String _resolveWebDavRootUrl(SourceManifest source, {String? overrideKey}) {
    final rawServer =
        (overrideKey != null
                ? source.config[overrideKey]?.toString()
                : null) ??
            source.config['serverUrl']?.toString() ??
            '';
    var base = rawServer.trim();
    if (base.isEmpty) {
      final host = source.config['host']?.toString().trim() ?? '';
      final port = source.config['port']?.toString().trim() ?? '';
      final useTls = source.config['useHttps'] == true;
      final scheme = useTls ? 'https' : 'http';
      if (host.isNotEmpty) {
        base = port.isNotEmpty ? '$scheme://$host:$port' : '$scheme://$host';
      }
    }
    final subPath = source.config['basePath']?.toString().trim() ?? '';
    if (base.isEmpty) {
      throw YspException(
        YspErrorCode.parseError,
        '缺少 WebDAV 服务器地址',
        sourceId: source.id,
      );
    }
    if (subPath.isEmpty || subPath == '/') {
      return _ensureTrailingSlash(base);
    }
    final cleanBase = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    final cleanPath = subPath.startsWith('/') ? subPath : '/$subPath';
    return _ensureTrailingSlash('$cleanBase$cleanPath');
  }

  Map<String, String> _buildBasicAuthHeaders(SourceManifest source) {
    final headers = Map<String, String>.from(source.headers);
    final user = source.config['username']?.toString() ?? '';
    final pass = source.config['password']?.toString() ?? '';
    if (user.isNotEmpty || pass.isNotEmpty) {
      final token = base64Encode(utf8.encode('$user:$pass'));
      headers['Authorization'] = 'Basic $token';
    }
    return headers;
  }

  Future<List<_DavEntry>> _propfindWebDav(
    SourceManifest source,
    String directoryUrl,
  ) async {
    final targetUrl = _ensureTrailingSlash(directoryUrl);
    final headers = {
      ..._buildBasicAuthHeaders(source),
      'Depth': '1',
      'Content-Type': 'application/xml; charset=utf-8',
    };
    const body =
        '<?xml version="1.0" encoding="utf-8" ?>'
        '<D:propfind xmlns:D="DAV:">'
        '<D:prop><D:displayname/><D:getcontentlength/><D:getcontenttype/><D:resourcetype/></D:prop>'
        '</D:propfind>';

    _context.emitLog(source.id, SourceLogLevel.debug, 'WebDAV PROPFIND $targetUrl');
    final Response<String> resp;
    try {
      resp = await _context.dio.request<String>(
        targetUrl,
        data: body,
        options: Options(
          method: 'PROPFIND',
          headers: headers,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '连接 WebDAV 服务器失败：${e.message ?? e.type.name}',
        sourceId: source.id,
        cause: e,
      );
    }

    final code = resp.statusCode ?? 0;
    if (code == 401 || code == 403) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        'WebDAV 认证失败（HTTP $code），请检查用户名与密码',
        sourceId: source.id,
      );
    }
    if (code < 200 || code >= 300) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        'WebDAV 请求返回异常状态码 HTTP $code',
        sourceId: source.id,
      );
    }

    return _parseDavXml(targetUrl, resp.data ?? '');
  }

  List<_DavEntry> _parseDavXml(String requestUrl, String xmlText) {
    if (xmlText.trim().isEmpty) return const [];
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xmlText);
    } catch (_) {
      return const [];
    }

    final reqUri = Uri.parse(requestUrl);
    final reqNormPath = _normalizeDavPath(reqUri.path);
    final entries = <_DavEntry>[];

    final responses = doc.descendants.whereType<XmlElement>().where(
      (e) => e.name.local.toLowerCase() == 'response',
    );
    for (final node in responses) {
      final hrefText = _findChildText(node, 'href')?.trim() ?? '';
      if (hrefText.isEmpty) continue;
      final resolvedUri = reqUri.resolve(hrefText);
      final resolvedNormPath = _normalizeDavPath(resolvedUri.path);
      if (resolvedNormPath == reqNormPath) continue;

      final isCollection = node.descendants.whereType<XmlElement>().any(
        (e) => e.name.local.toLowerCase() == 'collection',
      );
      final rawDisplay = _findChildText(node, 'displayname')?.trim();
      final decodedSegments = resolvedUri.pathSegments
          .where((s) => s.isNotEmpty)
          .toList();
      final fallbackName = decodedSegments.isNotEmpty
          ? Uri.decodeComponent(decodedSegments.last)
          : resolvedUri.toString();
      final name = (rawDisplay != null && rawDisplay.isNotEmpty)
          ? rawDisplay
          : fallbackName;

      final sizeStr = _findChildText(node, 'getcontentlength')?.trim() ?? '';
      final sizeBytes = int.tryParse(sizeStr) ?? 0;

      entries.add(
        _DavEntry(
          name: name,
          url: isCollection
              ? _ensureTrailingSlash(resolvedUri.toString())
              : resolvedUri.toString(),
          isDirectory: isCollection,
          sizeBytes: sizeBytes,
        ),
      );
    }
    return entries;
  }

  Future<List<CategoryTab>> _loadWebDavTabs(
    SourceManifest source, {
    String? rootOverride,
  }) async {
    final rootUrl =
        rootOverride ?? _resolveWebDavRootUrl(source);
    final entries = await _propfindWebDav(source, rootUrl);
    final dirs = entries.where((e) => e.isDirectory).toList();
    return [
      CategoryTab(
        id: 'root',
        title: '根目录',
        target: PageTarget(type: 'webdav_dir', id: rootUrl, title: '根目录'),
      ),
      for (final d in dirs)
        CategoryTab(
          id: d.url,
          title: d.name,
          target: PageTarget(type: 'webdav_dir', id: d.url, title: d.name),
        ),
    ];
  }

  Future<ContentPage> _loadWebDavPage(
    SourceManifest source,
    PageTarget target, {
    required int page,
    required int pageSize,
    String? rootOverride,
  }) async {
    final dirUrl = target.id.isNotEmpty
        ? target.id
        : (rootOverride ?? _resolveWebDavRootUrl(source));
    final entries = await _propfindWebDav(source, dirUrl);
    final authHeaders = _buildBasicAuthHeaders(source);
    final items = <MediaItem>[];
    for (final entry in entries) {
      if (entry.isDirectory || !_isVideoFileName(entry.name)) continue;
      final cleanTitle = _stripFileExt(entry.name);
      final extLabel = _extractExtUpper(entry.name);
      items.add(
        MediaItem(
          id: entry.url,
          sourceId: source.id,
          title: cleanTitle,
          subtitle: entry.sizeBytes > 0 ? _formatBytes(entry.sizeBytes) : null,
          badge: extLabel,
          playStream: PlayableStream(
            url: entry.url,
            format: UrlTemplate.inferStreamFormat(entry.url),
            headers: authHeaders,
          ),
          isShortVideo: true,
        ),
      );
    }
    return _paginate(items, page: page, pageSize: pageSize);
  }

  Future<ContentPage> _searchWebDav(
    SourceManifest source,
    String keyword, {
    required int page,
    String? rootOverride,
  }) async {
    final rootUrl = rootOverride ?? _resolveWebDavRootUrl(source);
    final pageRes = await _loadWebDavPage(
      source,
      PageTarget(type: 'webdav_dir', id: rootUrl),
      page: 1,
      pageSize: 200,
    );
    final lower = keyword.toLowerCase();
    final matched = pageRes.allItems
        .where((i) => i.title.toLowerCase().contains(lower))
        .toList();
    return _paginate(matched, page: page, pageSize: 30);
  }

  // ==================== 2. Emby / Jellyfin 协议实现 ====================

  Future<({String baseUrl, String token, String userId})> _ensureEmbyAuth(
    SourceManifest source,
  ) async {
    final rawServer = source.config['serverUrl']?.toString().trim() ?? '';
    if (rawServer.isEmpty) {
      throw YspException(
        YspErrorCode.parseError,
        '请填写 Emby / Jellyfin 服务器地址',
        sourceId: source.id,
      );
    }
    final base = _trimTrailingSlash(rawServer);

    final directKey = source.config['apiKey']?.toString().trim() ?? '';
    final explicitUserId = source.config['userId']?.toString().trim() ?? '';
    if (directKey.isNotEmpty) {
      return (baseUrl: base, token: directKey, userId: explicitUserId);
    }

    // 尝试从源隔离 KV 读已登录会话
    final cachedRaw = await _context.readKv(source.id, 'emby_session');
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final map = jsonDecode(cachedRaw);
        if (map is Map<String, dynamic>) {
          final tok = map['token']?.toString() ?? '';
          final uid = map['userId']?.toString() ?? '';
          if (tok.isNotEmpty) {
            return (baseUrl: base, token: tok, userId: uid);
          }
        }
      } catch (_) {}
    }

    final username = source.config['username']?.toString().trim() ?? '';
    final password = source.config['password']?.toString() ?? '';
    if (username.isEmpty) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '请填写 API Key 或登录账号密码',
        sourceId: source.id,
      );
    }

    _context.emitLog(source.id, SourceLogLevel.info, '登录媒体服务器：$base');
    final resp = await _context.dio.post<Map<String, dynamic>>(
      '$base/Users/AuthenticateByName',
      data: {'Username': username, 'Pw': password},
      options: Options(
        headers: {
          'X-Emby-Authorization':
              'MediaBrowser Client="YuanSP", Device="Mobile", DeviceId="${source.id}", Version="3.0.0"',
          'Content-Type': 'application/json',
        },
        validateStatus: (_) => true,
      ),
    );
    final code = resp.statusCode ?? 0;
    if (code < 200 || code >= 300 || resp.data == null) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '媒体服务器认证失败（HTTP $code），请检查账号或密码',
        sourceId: source.id,
      );
    }
    final token = resp.data!['AccessToken']?.toString() ?? '';
    final userObj = resp.data!['User'];
    final userId = userObj is Map ? (userObj['Id']?.toString() ?? '') : '';
    if (token.isEmpty) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '服务器未返回有效的访问令牌',
        sourceId: source.id,
      );
    }
    await _context.writeKv(
      source.id,
      'emby_session',
      jsonEncode({'token': token, 'userId': userId}),
    );
    return (baseUrl: base, token: token, userId: userId);
  }

  Future<List<CategoryTab>> _loadEmbyTabs(SourceManifest source) async {
    final auth = await _ensureEmbyAuth(source);
    final viewsPath = auth.userId.isNotEmpty
        ? '${auth.baseUrl}/Users/${auth.userId}/Views'
        : '${auth.baseUrl}/Library/MediaFolders';
    final resp = await _context.dio.get<Map<String, dynamic>>(
      viewsPath,
      options: Options(
        headers: {'X-Emby-Token': auth.token},
        validateStatus: (_) => true,
      ),
    );
    if ((resp.statusCode ?? 0) >= 200 &&
        (resp.statusCode ?? 0) < 300 &&
        resp.data != null) {
      final rawItems = resp.data!['Items'];
      if (rawItems is List && rawItems.isNotEmpty) {
        final tabs = <CategoryTab>[];
        for (final entry in rawItems) {
          if (entry is! Map) continue;
          final id = entry['Id']?.toString() ?? '';
          final name = entry['Name']?.toString() ?? '媒体库';
          if (id.isEmpty) continue;
          tabs.add(
            CategoryTab(
              id: id,
              title: name,
              target: PageTarget(type: 'emby_view', id: id, title: name),
            ),
          );
        }
        if (tabs.isNotEmpty) return tabs;
      }
    }
    return const [
      CategoryTab(
        id: 'all',
        title: '全部媒体',
        target: PageTarget(type: 'emby_view', id: '', title: '全部媒体'),
      ),
    ];
  }

  Future<ContentPage> _loadEmbyPage(
    SourceManifest source,
    PageTarget target, {
    required int page,
    required int pageSize,
    String? searchTerm,
  }) async {
    final auth = await _ensureEmbyAuth(source);
    final startIndex = (page - 1) * pageSize;
    final path = auth.userId.isNotEmpty
        ? '${auth.baseUrl}/Users/${auth.userId}/Items'
        : '${auth.baseUrl}/Items';

    final query = <String, dynamic>{
      'Recursive': 'true',
      'IncludeItemTypes': 'Movie,Series,Episode,Video',
      'Fields': 'Overview,RunTimeTicks,ProductionYear',
      'StartIndex': startIndex,
      'Limit': pageSize,
      if (target.id.isNotEmpty && target.id != 'all') 'ParentId': target.id,
      if (searchTerm != null && searchTerm.isNotEmpty)
        'SearchTerm': searchTerm,
    };

    final resp = await _context.dio.get<Map<String, dynamic>>(
      path,
      queryParameters: query,
      options: Options(
        headers: {'X-Emby-Token': auth.token},
        validateStatus: (_) => true,
      ),
    );
    if ((resp.statusCode ?? 0) < 200 ||
        (resp.statusCode ?? 0) >= 300 ||
        resp.data == null) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '获取媒体库内容失败（HTTP ${resp.statusCode}）',
        sourceId: source.id,
      );
    }

    final totalCount = (resp.data!['TotalRecordCount'] as num?)?.toInt() ?? 0;
    final rawItems = resp.data!['Items'];
    final items = <MediaItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final id = raw['Id']?.toString() ?? '';
        final name = raw['Name']?.toString() ?? '未命名';
        final type = raw['Type']?.toString() ?? '';
        if (id.isEmpty) continue;

        final coverUrl =
            '${auth.baseUrl}/Items/$id/Images/Primary?maxHeight=720&quality=90&api_key=${Uri.encodeQueryComponent(auth.token)}';
        final year = raw['ProductionYear']?.toString();
        final ticks = (raw['RunTimeTicks'] as num?)?.toInt() ?? 0;
        final durSec = ticks > 0 ? (ticks ~/ 10000000) : null;
        final isSeries = type == 'Series';

        items.add(
          MediaItem(
            id: id,
            sourceId: source.id,
            title: name,
            subtitle: year != null ? '$year 年' : null,
            badge: isSeries ? '剧集' : null,
            summary: raw['Overview']?.toString(),
            cover: MediaResource(url: coverUrl),
            durationSec: durSec,
            detailTarget: isSeries
                ? PageTarget(type: 'emby_series', id: id, title: name)
                : null,
            playStream: isSeries
                ? null
                : PlayableStream(
                    url:
                        '${auth.baseUrl}/Videos/$id/stream?static=true&MediaSourceId=$id&api_key=${Uri.encodeQueryComponent(auth.token)}',
                    format: StreamFormat.auto,
                    headers: {'X-Emby-Token': auth.token},
                  ),
            isShortVideo: !isSeries,
          ),
        );
      }
    }

    final hasMore = startIndex + items.length < totalCount;
    return ContentPage(
      sections: [
        ContentSection(
          id: target.id.isNotEmpty ? target.id : 'emby',
          title: target.title,
          layoutHint: LayoutHint.posterGrid,
          items: items,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
    );
  }

  Future<VideoDetail> _loadEmbyDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final auth = await _ensureEmbyAuth(source);
    final resp = await _context.dio.get<Map<String, dynamic>>(
      '${auth.baseUrl}/Shows/${target.id}/Episodes',
      queryParameters: {
        if (auth.userId.isNotEmpty) 'UserId': auth.userId,
        'Fields': 'Overview',
      },
      options: Options(
        headers: {'X-Emby-Token': auth.token},
        validateStatus: (_) => true,
      ),
    );
    final episodes = <EpisodeItem>[];
    final rawItems = resp.data?['Items'];
    if (rawItems is List) {
      var idx = 0;
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final epId = raw['Id']?.toString() ?? '';
        final epName = raw['Name']?.toString() ?? '第 ${idx + 1} 集';
        if (epId.isEmpty) continue;
        episodes.add(
          EpisodeItem(
            id: epId,
            title: epName,
            index: idx++,
            stream: PlayableStream(
              url:
                  '${auth.baseUrl}/Videos/$epId/stream?static=true&MediaSourceId=$epId&api_key=${Uri.encodeQueryComponent(auth.token)}',
              format: StreamFormat.auto,
              headers: {'X-Emby-Token': auth.token},
            ),
          ),
        );
      }
    }
    return VideoDetail(
      id: target.id,
      sourceId: source.id,
      title: target.title ?? target.id,
      cover: MediaResource(
        url:
            '${auth.baseUrl}/Items/${target.id}/Images/Primary?maxHeight=720&api_key=${Uri.encodeQueryComponent(auth.token)}',
      ),
      routes: [
        if (episodes.isNotEmpty)
          PlayRoute(id: 'emby_eps', name: '直连媒体流', episodes: episodes),
      ],
    );
  }

  Future<ContentPage> _searchEmby(
    SourceManifest source,
    String keyword, {
    required int page,
  }) async {
    return _loadEmbyPage(
      source,
      const PageTarget(type: 'emby_search', id: ''),
      page: page,
      pageSize: 30,
      searchTerm: keyword,
    );
  }

  // ==================== 3. Plex 协议实现 ====================

  ({String baseUrl, String token}) _plexCreds(SourceManifest source) {
    final raw = source.config['serverUrl']?.toString().trim() ?? '';
    final token =
        source.config['apiKey']?.toString().trim() ??
        source.config['password']?.toString().trim() ??
        '';
    if (raw.isEmpty) {
      throw YspException(
        YspErrorCode.parseError,
        '请填写 Plex 服务器地址',
        sourceId: source.id,
      );
    }
    if (token.isEmpty) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '请填写 Plex X-Plex-Token',
        sourceId: source.id,
      );
    }
    return (baseUrl: _trimTrailingSlash(raw), token: token);
  }

  Future<List<CategoryTab>> _loadPlexTabs(SourceManifest source) async {
    final creds = _plexCreds(source);
    final resp = await _context.dio.get<Map<String, dynamic>>(
      '${creds.baseUrl}/library/sections',
      options: Options(
        headers: {
          'X-Plex-Token': creds.token,
          'Accept': 'application/json',
        },
        validateStatus: (_) => true,
      ),
    );
    final dirs = resp.data?['MediaContainer']?['Directory'];
    if (dirs is List && dirs.isNotEmpty) {
      final tabs = <CategoryTab>[];
      for (final d in dirs) {
        if (d is! Map) continue;
        final key = d['key']?.toString() ?? '';
        final title = d['title']?.toString() ?? '片库';
        if (key.isEmpty) continue;
        tabs.add(
          CategoryTab(
            id: key,
            title: title,
            target: PageTarget(type: 'plex_sec', id: key, title: title),
          ),
        );
      }
      if (tabs.isNotEmpty) return tabs;
    }
    throw YspException(
      YspErrorCode.networkUnreachable,
      '无法连接 Plex 片库（HTTP ${resp.statusCode}）',
      sourceId: source.id,
    );
  }

  Future<ContentPage> _loadPlexPage(
    SourceManifest source,
    PageTarget target, {
    required int page,
    required int pageSize,
  }) async {
    final creds = _plexCreds(source);
    final start = (page - 1) * pageSize;
    final resp = await _context.dio.get<Map<String, dynamic>>(
      '${creds.baseUrl}/library/sections/${target.id}/all',
      queryParameters: {
        'X-Plex-Container-Start': start,
        'X-Plex-Container-Size': pageSize,
      },
      options: Options(
        headers: {
          'X-Plex-Token': creds.token,
          'Accept': 'application/json',
        },
        validateStatus: (_) => true,
      ),
    );
    final items = _parsePlexMetadataList(
      source,
      creds.baseUrl,
      creds.token,
      resp.data?['MediaContainer']?['Metadata'],
    );
    final total =
        (resp.data?['MediaContainer']?['totalSize'] as num?)?.toInt() ?? 0;
    final hasMore = start + items.length < total;
    return ContentPage(
      sections: [
        ContentSection(
          id: target.id,
          title: target.title,
          layoutHint: LayoutHint.posterGrid,
          items: items,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
    );
  }

  Future<ContentPage> _searchPlex(
    SourceManifest source,
    String keyword, {
    required int page,
  }) async {
    final creds = _plexCreds(source);
    final resp = await _context.dio.get<Map<String, dynamic>>(
      '${creds.baseUrl}/search',
      queryParameters: {'query': keyword},
      options: Options(
        headers: {
          'X-Plex-Token': creds.token,
          'Accept': 'application/json',
        },
        validateStatus: (_) => true,
      ),
    );
    final items = _parsePlexMetadataList(
      source,
      creds.baseUrl,
      creds.token,
      resp.data?['MediaContainer']?['Metadata'],
    );
    return _paginate(items, page: page, pageSize: 30);
  }

  List<MediaItem> _parsePlexMetadataList(
    SourceManifest source,
    String baseUrl,
    String token,
    Object? rawMetadata,
  ) {
    if (rawMetadata is! List) return const [];
    final encodedTok = Uri.encodeQueryComponent(token);
    final result = <MediaItem>[];
    for (final raw in rawMetadata) {
      if (raw is! Map) continue;
      final id = raw['ratingKey']?.toString() ?? '';
      final title = raw['title']?.toString() ?? '未命名';
      if (id.isEmpty) continue;
      final thumb = raw['thumb']?.toString() ?? '';
      final coverUrl = thumb.isNotEmpty
          ? '$baseUrl$thumb?X-Plex-Token=$encodedTok'
          : '';
      String? partKey;
      final mediaList = raw['Media'];
      if (mediaList is List && mediaList.isNotEmpty && mediaList.first is Map) {
        final parts = mediaList.first['Part'];
        if (parts is List && parts.isNotEmpty && parts.first is Map) {
          partKey = parts.first['key']?.toString();
        }
      }
      if (partKey == null || partKey.isEmpty) continue;
      final streamUrl = '$baseUrl$partKey?X-Plex-Token=$encodedTok';
      result.add(
        MediaItem(
          id: id,
          sourceId: source.id,
          title: title,
          subtitle: raw['year']?.toString(),
          summary: raw['summary']?.toString(),
          cover: coverUrl.isNotEmpty ? MediaResource(url: coverUrl) : null,
          playStream: PlayableStream(
            url: streamUrl,
            format: StreamFormat.auto,
            headers: {'X-Plex-Token': token},
          ),
          isShortVideo: true,
        ),
      );
    }
    return result;
  }

  // ==================== 4. FTP 协议实现 ====================

  Future<List<_DavEntry>> _listFtpDir(
    SourceManifest source,
    String remoteDir,
  ) async {
    final host = source.config['host']?.toString().trim() ?? '';
    final port =
        int.tryParse(source.config['port']?.toString().trim() ?? '') ?? 21;
    final user =
        (source.config['username']?.toString().trim().isNotEmpty ?? false)
        ? source.config['username']!.toString().trim()
        : 'anonymous';
    final pass =
        (source.config['password']?.toString().isNotEmpty ?? false)
        ? source.config['password']!.toString()
        : 'anonymous@';
    if (host.isEmpty) {
      throw YspException(
        YspErrorCode.parseError,
        '缺少 FTP 服务器主机地址',
        sourceId: source.id,
      );
    }

    _context.emitLog(source.id, SourceLogLevel.debug, '连接 FTP $host:$port$remoteDir');
    final _FtpControl control;
    try {
      control = await _FtpControl.connect(host, port);
    } on Object catch (e) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '连接 FTP 服务器 $host:$port 失败：$e',
        sourceId: source.id,
        cause: e,
      );
    }

    try {
      await control.readBanner();
      await control.command('USER $user');
      final passResp = await control.command('PASS $pass');
      if (passResp.startsWith('5')) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          'FTP 登录被拒绝，请检查账号和密码',
          sourceId: source.id,
        );
      }
      await control.command('OPTS UTF8 ON');
      await control.command('TYPE I');
      final cleanDir = remoteDir.isEmpty ? '/' : remoteDir;
      await control.command('CWD $cleanDir');
      final pasvResp = await control.command('PASV');
      final pasvEndpoint = _parseFtpPasv(pasvResp, host);
      if (pasvEndpoint == null) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          'FTP 服务器未进入被动传输模式：$pasvResp',
          sourceId: source.id,
        );
      }
      final dataSocket = await Socket.connect(
        pasvEndpoint.$1,
        pasvEndpoint.$2,
        timeout: const Duration(seconds: 8),
      );
      await control.command('LIST');
      final listingBytes = await _drainSocket(dataSocket);
      final listingText = utf8.decode(listingBytes, allowMalformed: true);
      final httpBase =
          source.config['httpBaseUrl']?.toString().trim() ?? '';

      final entries = <_DavEntry>[];
      for (final rawLine in const LineSplitter().convert(listingText)) {
        final parsed = _parseUnixFtpLine(rawLine);
        if (parsed == null) continue;
        final joinedPath = cleanDir.endsWith('/')
            ? '$cleanDir${parsed.name}'
            : '$cleanDir/${parsed.name}';
        final playUrl = httpBase.isNotEmpty
            ? '${_trimTrailingSlash(httpBase)}${joinedPath.startsWith('/') ? joinedPath : '/$joinedPath'}'
            : 'ftp://${Uri.encodeComponent(user)}:${Uri.encodeComponent(pass)}@$host:$port$joinedPath';
        entries.add(
          _DavEntry(
            name: parsed.name,
            url: parsed.isDirectory ? joinedPath : playUrl,
            isDirectory: parsed.isDirectory,
            sizeBytes: parsed.sizeBytes,
          ),
        );
      }
      return entries;
    } finally {
      await control.close();
    }
  }

  Future<List<CategoryTab>> _loadFtpTabs(SourceManifest source) async {
    final basePath = source.config['basePath']?.toString().trim() ?? '/';
    final cleanBase = basePath.isEmpty ? '/' : basePath;
    final entries = await _listFtpDir(source, cleanBase);
    final dirs = entries.where((e) => e.isDirectory).toList();
    return [
      CategoryTab(
        id: cleanBase,
        title: '根目录',
        target: PageTarget(type: 'ftp_dir', id: cleanBase, title: '根目录'),
      ),
      for (final d in dirs)
        CategoryTab(
          id: d.url,
          title: d.name,
          target: PageTarget(type: 'ftp_dir', id: d.url, title: d.name),
        ),
    ];
  }

  Future<ContentPage> _loadFtpPage(
    SourceManifest source,
    PageTarget target, {
    required int page,
    required int pageSize,
  }) async {
    final dirPath = target.id.isNotEmpty
        ? target.id
        : (source.config['basePath']?.toString().trim() ?? '/');
    final entries = await _listFtpDir(source, dirPath);
    final items = <MediaItem>[];
    for (final e in entries) {
      if (e.isDirectory || !_isVideoFileName(e.name)) continue;
      items.add(
        MediaItem(
          id: e.url,
          sourceId: source.id,
          title: _stripFileExt(e.name),
          subtitle: e.sizeBytes > 0 ? _formatBytes(e.sizeBytes) : null,
          badge: _extractExtUpper(e.name),
          playStream: PlayableStream(
            url: e.url,
            format: UrlTemplate.inferStreamFormat(e.url),
          ),
          isShortVideo: true,
        ),
      );
    }
    return _paginate(items, page: page, pageSize: pageSize);
  }

  Future<ContentPage> _searchFtp(
    SourceManifest source,
    String keyword, {
    required int page,
  }) async {
    final basePath = source.config['basePath']?.toString().trim() ?? '/';
    final pageRes = await _loadFtpPage(
      source,
      PageTarget(type: 'ftp_dir', id: basePath),
      page: 1,
      pageSize: 200,
    );
    final lower = keyword.toLowerCase();
    final matched = pageRes.allItems
        .where((i) => i.title.toLowerCase().contains(lower))
        .toList();
    return _paginate(matched, page: page, pageSize: 30);
  }

  // ==================== 5. SMB / NAS 协议实现 ====================

  Future<List<CategoryTab>> _loadSmbTabs(SourceManifest source) async {
    final webdavCompanion =
        source.config['webdavUrl']?.toString().trim() ?? '';
    if (webdavCompanion.isNotEmpty) {
      return _loadWebDavTabs(
        source,
        rootOverride: _resolveWebDavRootUrl(source, overrideKey: 'webdavUrl'),
      );
    }
    await _verifySmbReachability(source);
    return const [
      CategoryTab(
        id: 'smb_root',
        title: '共享目录',
        target: PageTarget(type: 'smb_root', id: 'smb_root', title: '共享目录'),
      ),
    ];
  }

  Future<ContentPage> _loadSmbPage(
    SourceManifest source,
    PageTarget target, {
    required int page,
    required int pageSize,
  }) async {
    final webdavCompanion =
        source.config['webdavUrl']?.toString().trim() ?? '';
    if (webdavCompanion.isNotEmpty) {
      return _loadWebDavPage(
        source,
        target,
        page: page,
        pageSize: pageSize,
        rootOverride: _resolveWebDavRootUrl(source, overrideKey: 'webdavUrl'),
      );
    }
    await _verifySmbReachability(source);
    throw YspException(
      YspErrorCode.parseError,
      '局域网 NAS 主机在线。请在配置中开启并填入 NAS 的 WebDAV 访问地址以获得高清硬解与倍速体验',
      sourceId: source.id,
    );
  }

  Future<ContentPage> _searchSmb(
    SourceManifest source,
    String keyword, {
    required int page,
  }) async {
    final webdavCompanion =
        source.config['webdavUrl']?.toString().trim() ?? '';
    if (webdavCompanion.isNotEmpty) {
      return _searchWebDav(
        source,
        keyword,
        page: page,
        rootOverride: _resolveWebDavRootUrl(source, overrideKey: 'webdavUrl'),
      );
    }
    return const ContentPage();
  }

  Future<void> _verifySmbReachability(SourceManifest source) async {
    final host = source.config['host']?.toString().trim() ?? '';
    final port =
        int.tryParse(source.config['port']?.toString().trim() ?? '') ?? 445;
    if (host.isEmpty) {
      throw YspException(
        YspErrorCode.parseError,
        '缺少 NAS 主机 IP 或 SMB 服务器地址',
        sourceId: source.id,
      );
    }
    try {
      final sock = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 4),
      );
      await sock.close();
    } on Object catch (e) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '无法连接到局域网主机 $host:$port（$e），请检查同一 Wi-Fi 网络或服务状态',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  // ==================== 公共辅助工具 ====================

  ContentPage _paginate(
    List<MediaItem> all, {
    required int page,
    required int pageSize,
  }) {
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 30 : pageSize;
    final start = (safePage - 1) * safeSize;
    if (start >= all.length) {
      return const ContentPage(sections: [], hasMore: false);
    }
    final end = start + safeSize > all.length ? all.length : start + safeSize;
    final slice = all.sublist(start, end);
    final hasMore = end < all.length;
    return ContentPage(
      sections: [
        ContentSection(
          id: 'network_list',
          layoutHint: LayoutHint.posterGrid,
          items: slice,
        ),
      ],
      hasMore: hasMore,
      nextPage: hasMore ? safePage + 1 : null,
    );
  }

  String? _findChildText(XmlElement parent, String localName) {
    final lowerTarget = localName.toLowerCase();
    for (final child in parent.descendants.whereType<XmlElement>()) {
      if (child.name.local.toLowerCase() == lowerTarget) {
        return child.innerText;
      }
    }
    return null;
  }

  String _ensureTrailingSlash(String url) => url.endsWith('/') ? url : '$url/';

  String _trimTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  String _normalizeDavPath(String rawPath) {
    var decoded = rawPath;
    try {
      decoded = Uri.decodeFull(rawPath);
    } catch (_) {}
    if (decoded.length > 1 && decoded.endsWith('/')) {
      decoded = decoded.substring(0, decoded.length - 1);
    }
    return decoded;
  }

  bool _isVideoFileName(String name) {
    final lower = name.toLowerCase();
    for (final ext in _videoExtensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  String _stripFileExt(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return name;
    return name.substring(0, dot);
  }

  String? _extractExtUpper(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot >= name.length - 1) return null;
    return name.substring(dot + 1).toUpperCase();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static (String, int)? _parseFtpPasv(String response, String fallbackHost) {
    final m = RegExp(r'\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\)').firstMatch(
      response,
    );
    if (m == null) return null;
    final ip = '${m.group(1)}.${m.group(2)}.${m.group(3)}.${m.group(4)}';
    final p1 = int.parse(m.group(5)!);
    final p2 = int.parse(m.group(6)!);
    final port = (p1 << 8) + p2;
    // 对内网或 NAT 地址优先回退连接原主机
    final effectiveHost = ip == '0.0.0.0' ? fallbackHost : ip;
    return (effectiveHost, port);
  }

  static ({String name, bool isDirectory, int sizeBytes})? _parseUnixFtpLine(
    String rawLine,
  ) {
    final line = rawLine.trim();
    if (line.isEmpty) return null;
    final unixMatch = RegExp(
      r'^([drwxsStTl\-]{10})\s+\d+\s+\S+\s+\S+\s+(\d+)\s+\S+\s+\S+\s+\S+\s+(.+)$',
    ).firstMatch(line);
    if (unixMatch != null) {
      final perms = unixMatch.group(1)!;
      final size = int.tryParse(unixMatch.group(2)!) ?? 0;
      final name = unixMatch.group(3)!.trim();
      if (name == '.' || name == '..') return null;
      return (
        name: name,
        isDirectory: perms.startsWith('d'),
        sizeBytes: size,
      );
    }
    return null;
  }

  Future<List<int>> _drainSocket(Socket socket) async {
    final builder = <int>[];
    try {
      await for (final chunk in socket.timeout(const Duration(seconds: 10))) {
        builder.addAll(chunk);
      }
    } finally {
      await socket.close();
    }
    return builder;
  }
}

class _DavEntry {
  const _DavEntry({
    required this.name,
    required this.url,
    required this.isDirectory,
    this.sizeBytes = 0,
  });

  final String name;
  final String url;
  final bool isDirectory;
  final int sizeBytes;
}

class _FtpControl {
  _FtpControl._(this._socket, this._iterator);

  final Socket _socket;
  final StreamIterator<String> _iterator;

  static Future<_FtpControl> connect(String host, int port) async {
    final socket = await Socket.connect(
      host,
      port,
      timeout: const Duration(seconds: 8),
    );
    final lines = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter());
    return _FtpControl._(socket, StreamIterator<String>(lines));
  }

  Future<String> readBanner() => _readResponse();

  Future<String> command(String cmd) async {
    _socket.write('$cmd\r\n');
    await _socket.flush();
    return _readResponse();
  }

  Future<String> _readResponse() async {
    final buffer = StringBuffer();
    while (await _iterator.moveNext().timeout(const Duration(seconds: 8))) {
      final line = _iterator.current;
      buffer.writeln(line);
      if (line.length >= 4 &&
          RegExp(r'^\d{3} ').hasMatch(line)) {
        return line;
      }
    }
    return buffer.toString();
  }

  Future<void> close() async {
    try {
      _socket.write('QUIT\r\n');
    } catch (_) {}
    await _iterator.cancel();
    await _socket.close();
  }
}
