import 'dart:convert';

import 'package:ysp_protocol/ysp_protocol.dart';

import 'url_template.dart';

/// 解析旧版 `?headers=` 与 `?encrypt=1` URL 后的结构化结果。
class LegacyParsedUrl {
  const LegacyParsedUrl({
    required this.cleanUrl,
    this.headers = const {},
    this.decrypt,
    this.hasEncryptFlag = false,
  });

  /// 清理控制参数后的真实目标地址。
  final String cleanUrl;

  /// 从 `?headers=` Base64 JSON 中解析并 URL 解码后的请求头。
  final Map<String, String> headers;

  /// 若存在 `?encrypt=1`，附带的结构化解密规格。
  final MediaDecryptSpec? decrypt;

  /// 是否检测到旧版加密标记。
  final bool hasEncryptFlag;
}

/// 旧版安卓（lib-model v1）JS 模块兼容适配器。
///
/// 负责：
/// 1. 清洗旧版脚本文本（移除 `//CLEAT_START_TAG ... //CLEAT_END_TAG`）；
/// 2. 注入完整 Legacy 全局宿主函数垫片（同步加解密/KV + 异步网络桥接 + `httpQuick` 修复）；
/// 3. 自动将旧版同步网络调用改写为 `async/await` 形式以便在跨平台沙盒运行；
/// 4. 将旧版 `OpenModuleConfig` / `OpenModuleBeanItem` / `ModuleVideoInfo` / `OpenUserInfoBean`
///    及 `?headers=` / `?encrypt=1` 自动适配转换为 YSP-v2 模型。
abstract final class LegacyV1JsAdapter {
  static final RegExp _cleatTagPattern = RegExp(
    r'//CLEAT_START_TAG[\s\S]*?//CLEAT_END_TAG',
  );

  /// 清洗旧版 JS 模块中的标记块。
  static String cleanLegacyScript(String code) {
    return code.replaceAll(_cleatTagPattern, '').trim();
  }

  /// 识别并剥离旧版 URL 中夹带的 `?headers=`（Base64 JSON）与 `?encrypt=1` 参数。
  static LegacyParsedUrl parseLegacyResourceUrl(
    String rawUrl, {
    MediaDecryptSpec? fallbackDecrypt,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return const LegacyParsedUrl(cleanUrl: '');
    }

    // 兼容旧版脚本直接字符串拼接 `?encrypt=1` 导致出现多个 `?` 的情况
    final firstQuestion = trimmed.indexOf('?');
    if (firstQuestion < 0) {
      return LegacyParsedUrl(cleanUrl: trimmed);
    }

    final basePart = trimmed.substring(0, firstQuestion);
    final rawQuery = trimmed.substring(firstQuestion + 1).replaceAll('?', '&');
    final rawPairs = rawQuery.split('&').where((s) => s.isNotEmpty).toList();

    final keptPairs = <String>[];
    final headers = <String, String>{};
    var hasEncryptFlag = false;

    for (final pair in rawPairs) {
      final eqIdx = pair.indexOf('=');
      final rawKey = eqIdx >= 0 ? pair.substring(0, eqIdx) : pair;
      final rawVal = eqIdx >= 0 ? pair.substring(eqIdx + 1) : '';
      final lowerKey = rawKey.trim().toLowerCase();

      if (lowerKey == 'headers' && rawVal.isNotEmpty) {
        headers.addAll(_decodeLegacyHeadersParam(rawVal));
        continue;
      }
      if (lowerKey == 'encrypt' && (rawVal == '1' || rawVal == 'true')) {
        hasEncryptFlag = true;
        continue;
      }
      keptPairs.add(pair);
    }

    final cleanUrl = keptPairs.isEmpty
        ? basePart
        : '$basePart?${keptPairs.join('&')}';

    MediaDecryptSpec? decrypt;
    if (hasEncryptFlag) {
      decrypt = fallbackDecrypt ??
          const MediaDecryptSpec(
            algorithm: MediaDecryptAlgorithm.xor,
            key: '',
            headerMagicCheck: true,
          );
    }

    return LegacyParsedUrl(
      cleanUrl: cleanUrl,
      headers: Map<String, String>.unmodifiable(headers),
      decrypt: decrypt,
      hasEncryptFlag: hasEncryptFlag,
    );
  }

  /// 从源配置中提取预设的图片/流解密规则（如果存在）。
  static MediaDecryptSpec? extractConfiguredDecrypt(SourceManifest source) {
    final rawDecrypt =
        source.config['decrypt'] ?? source.config['imageDecrypt'];
    if (rawDecrypt is Map) {
      return MediaDecryptSpec.fromJson(JsonHelpers.asMap(rawDecrypt));
    }
    return null;
  }

  /// 将旧版 `getModuleConfig()` 返回的 JSON 补全到 [SourceManifest]。
  static SourceManifest mergeModuleConfig(
    SourceManifest base,
    dynamic rawConfig,
  ) {
    final map = _decodeJsonMap(rawConfig);
    if (map.isEmpty) return base;

    final mid = JsonHelpers.asNullableString(map['mid']);
    final moduleName = JsonHelpers.asNullableString(map['moduleName']);
    final shortInfo = JsonHelpers.asNullableString(map['shortInfo']);
    final info = JsonHelpers.asNullableString(map['info']);
    final version = JsonHelpers.asNullableString(map['version']);
    final updateUrl = JsonHelpers.asNullableString(map['updateUrl']);
    final hasSearch = JsonHelpers.asBool(map['hasSearch']);

    final caps = List<SourceCapability>.from(base.capabilities);
    if (hasSearch && !caps.contains(SourceCapability.search)) {
      caps.add(SourceCapability.search);
    }

    return base.copyWith(
      id: base.id.isEmpty ? (mid ?? base.id) : base.id,
      name: base.name.isEmpty ? (moduleName ?? base.name) : base.name,
      description:
          base.description.isEmpty ? (shortInfo ?? info ?? '') : base.description,
      version: version ?? base.version,
      updateUrl: updateUrl ?? base.updateUrl,
      capabilities: caps,
    );
  }

  /// 将旧版首页响应或 `TabBean` 列表适配为 [CategoryTab] 列表。
  static List<CategoryTab> convertLegacyTabs(
    dynamic rawJson,
    SourceManifest source,
  ) {
    final decoded = _decodeDynamic(rawJson);
    if (decoded is! List || decoded.isEmpty) {
      return const [
        CategoryTab(
          id: 'home',
          title: '首页',
          target: PageTarget(type: 'home', id: ''),
        ),
      ];
    }

    final tabs = <CategoryTab>[];
    for (var i = 0; i < decoded.length; i++) {
      final item = decoded[i];
      if (item is! Map) continue;
      final map = JsonHelpers.asMap(item);

      // 形态 1：TabBean { id, title }
      if (map.containsKey('id') && map.containsKey('title')) {
        final id = JsonHelpers.asString(map['id']);
        final title = JsonHelpers.asString(map['title'], fallback: '分类 ${i + 1}');
        tabs.add(
          CategoryTab(
            id: id,
            title: title,
            target: PageTarget(type: 'category', id: id, title: title),
          ),
        );
        continue;
      }

      // 形态 2：OpenModuleBeanItem 包含 tabInfo 或 more
      final tabInfo = map['tabInfo'] is Map
          ? JsonHelpers.asMap(map['tabInfo'])
          : (map['more'] is Map ? JsonHelpers.asMap(map['more']) : const {});
      if (tabInfo.isNotEmpty) {
        final id = JsonHelpers.asString(tabInfo['id'], fallback: 'tab_$i');
        final title = JsonHelpers.asString(
          tabInfo['title'],
          fallback: '推荐 ${i + 1}',
        );
        final type = JsonHelpers.asString(tabInfo['type'], fallback: 'category');
        tabs.add(
          CategoryTab(
            id: id,
            title: title,
            target: PageTarget(type: type, id: id, title: title),
            layoutHint: _mapItemStyleLayout(map['config']),
          ),
        );
      }
    }

    if (tabs.isEmpty) {
      return const [
        CategoryTab(
          id: 'home',
          title: '首页',
          target: PageTarget(type: 'home', id: ''),
        ),
      ];
    }
    return tabs;
  }

  /// 将旧版 `getCommonList` 返回的 JSON 适配为 YSP-v2 [ContentPage]。
  static ContentPage convertLegacyCommonList(
    dynamic rawJson,
    SourceManifest source, {
    int currentPage = 1,
    int pageSize = 20,
  }) {
    final decoded = _decodeDynamic(rawJson);
    if (decoded == null) return const ContentPage();

    // 兼容 SYSTEM_DEF_PAGE（如纯搜索源引导提示）
    if (decoded is Map) {
      final map = JsonHelpers.asMap(decoded);
      if (JsonHelpers.asString(map['type']) == 'SYSTEM_DEF_PAGE') {
        return const ContentPage(searchOnlyHint: true);
      }
      // 兼容直接返回单个 YSP-v2 ContentPage 结构
      if (map['sections'] is List) {
        return ContentPage.fromJson(map, fallbackSourceId: source.id);
      }
      if (map['list'] is List) {
        final section = _convertModuleBeanItem(map, source, 0);
        return ContentPage(
          sections: [section],
          hasMore: section.items.length >= pageSize,
          nextPage: section.items.length >= pageSize ? currentPage + 1 : null,
        );
      }
      return const ContentPage();
    }

    if (decoded is! List) return const ContentPage();
    if (decoded.isEmpty) {
      return const ContentPage(sections: [], hasMore: false);
    }

    final first = decoded.first;
    final sections = <ContentSection>[];
    if (first is Map &&
        (first.containsKey('list') ||
            first.containsKey('tabInfo') ||
            first.containsKey('more') ||
            first.containsKey('config'))) {
      for (var i = 0; i < decoded.length; i++) {
        final item = decoded[i];
        if (item is Map) {
          sections.add(
            _convertModuleBeanItem(JsonHelpers.asMap(item), source, i),
          );
        }
      }
    } else {
      // 直接是 List<OpenItemBean>
      final items = <MediaItem>[];
      for (final item in decoded) {
        if (item is Map) {
          items.add(_convertOpenItem(JsonHelpers.asMap(item), source));
        }
      }
      if (items.isNotEmpty) {
        sections.add(
          ContentSection(
            id: 'legacy_list',
            layoutHint: LayoutHint.posterGrid,
            items: items,
          ),
        );
      }
    }

    final totalCount = sections.fold<int>(0, (sum, s) => sum + s.items.length);
    final hasMore = totalCount >= pageSize;
    return ContentPage(
      sections: sections,
      hasMore: hasMore,
      nextPage: hasMore ? currentPage + 1 : null,
    );
  }

  /// 将旧版 `getVideoDetail` 返回的 `ModuleVideoInfo` JSON 适配为 [VideoDetail]。
  static VideoDetail convertLegacyVideoDetail(
    dynamic rawJson,
    SourceManifest source, {
    String fallbackId = '',
  }) {
    final map = _decodeJsonMap(rawJson);
    if (map.isEmpty) {
      return VideoDetail(id: fallbackId, sourceId: source.id, title: '');
    }

    // 若已是 YSP-v2 格式则直接复用
    if (map['routes'] is List) {
      return VideoDetail.fromJson(map, fallbackSourceId: source.id);
    }

    final fallbackDecrypt = extractConfiguredDecrypt(source);
    final rawCover = JsonHelpers.asNullableString(map['cover']);
    final coverResource =
        rawCover != null ? _buildMediaResource(rawCover, fallbackDecrypt) : null;

    final routes = <PlayRoute>[];
    final rawEpisodeGroups = map['episodeFromList'];
    if (rawEpisodeGroups is List) {
      for (var rIdx = 0; rIdx < rawEpisodeGroups.length; rIdx++) {
        final groupObj = rawEpisodeGroups[rIdx];
        if (groupObj is! Map) continue;
        final groupMap = JsonHelpers.asMap(groupObj);
        final routeName = JsonHelpers.asString(
          groupMap['title'] ?? groupMap['name'],
          fallback: '线路 ${rIdx + 1}',
        );
        final rawEpisodes = groupMap['episodeList'];
        final episodes = <EpisodeItem>[];
        if (rawEpisodes is List) {
          for (var eIdx = 0; eIdx < rawEpisodes.length; eIdx++) {
            final epObj = rawEpisodes[eIdx];
            if (epObj is! Map) continue;
            final epMap = JsonHelpers.asMap(epObj);
            final epTitle = JsonHelpers.asString(
              epMap['title'],
              fallback: '第${eIdx + 1}集',
            );
            final epId = JsonHelpers.asString(
              epMap['vid'] ?? epMap['id'],
              fallback: '${fallbackId}_${rIdx}_$eIdx',
            );
            final rawPlayerUrl = JsonHelpers.asNullableString(
              epMap['playerUrl'] ?? epMap['playUrl'] ?? epMap['url'],
            );
            final stream = rawPlayerUrl != null
                ? _buildPlayableStream(rawPlayerUrl, fallbackDecrypt)
                : null;
            episodes.add(
              EpisodeItem(
                id: epId,
                title: epTitle,
                stream: stream,
                index: eIdx,
              ),
            );
          }
        }
        routes.add(
          PlayRoute(
            id: 'route_$rIdx',
            name: routeName,
            episodes: episodes,
          ),
        );
      }
    }

    final detailText = JsonHelpers.asString(map['detail']);
    final infoText = JsonHelpers.asString(map['info']);

    return VideoDetail(
      id: JsonHelpers.asString(map['id'] ?? map['videoId'], fallback: fallbackId),
      sourceId: source.id,
      title: JsonHelpers.asString(map['title']),
      cover: coverResource,
      score: JsonHelpers.asNullableString(map['score']),
      summary: detailText.isNotEmpty ? detailText : infoText,
      remarks: JsonHelpers.asNullableString(map['infoShort']),
      originName: JsonHelpers.asNullableString(map['resolveFromTitle']),
      originUrl: JsonHelpers.asNullableString(map['resolveFromUrl']),
      routes: routes,
      danmakuUrl: JsonHelpers.asNullableString(map['danmakuUrl']),
    );
  }

  /// 将旧版 `getVideoPlayUrl` 返回值（URL 字符串或 JSON）适配为 [PlayableStream]。
  static PlayableStream convertLegacyPlayUrl(
    String rawResult,
    SourceManifest source,
  ) {
    final trimmed = rawResult.trim();
    if (trimmed.isEmpty) {
      return const PlayableStream(url: '');
    }

    final fallbackDecrypt = extractConfiguredDecrypt(source);

    // 兼容 JSON 字符串返回
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final map = JsonHelpers.asMap(decoded);
          final parsed = PlayableStream.fromJson({
            ...map,
            'url': map['url'] ?? map['playUrl'] ?? map['playerUrl'] ?? '',
          });
          if (parsed.url.isEmpty) return parsed;
          final urlInfo = parseLegacyResourceUrl(
            parsed.url,
            fallbackDecrypt: parsed.decrypt ?? fallbackDecrypt,
          );
          final mergedHeaders = <String, String>{
            ...parsed.headers,
            ...urlInfo.headers,
          };
          return parsed.copyWith(
            url: urlInfo.cleanUrl,
            format: parsed.format == StreamFormat.auto
                ? UrlTemplate.inferStreamFormat(urlInfo.cleanUrl)
                : parsed.format,
            headers: mergedHeaders,
            decrypt: urlInfo.decrypt ?? parsed.decrypt,
          );
        }
      } on FormatException {
        // 回退当作普通 URL 字符串处理
      }
    }

    return _buildPlayableStream(trimmed, fallbackDecrypt);
  }

  /// 将旧版 `getUserInfo` 返回的 `OpenUserInfoBean` 适配为 [CreatorProfile]。
  static CreatorProfile convertLegacyUserInfo(
    dynamic rawJson,
    SourceManifest source,
    String creatorId,
  ) {
    final map = _decodeJsonMap(rawJson);
    if (map.isEmpty) {
      return CreatorProfile(id: creatorId, name: '创作者');
    }

    final fallbackDecrypt = extractConfiguredDecrypt(source);
    final rawAvatar = JsonHelpers.asNullableString(
      map['avatar'] ?? map['cover'],
    );
    String? rawBanner = JsonHelpers.asNullableString(map['banner']);
    if (rawBanner == null && map['bgCover'] is List) {
      final list = JsonHelpers.asStringList(map['bgCover']);
      if (list.isNotEmpty) rawBanner = list.first;
    }

    return CreatorProfile(
      id: JsonHelpers.asString(map['id'], fallback: creatorId),
      name: JsonHelpers.asString(map['name'], fallback: '创作者'),
      avatar:
          rawAvatar != null ? _buildMediaResource(rawAvatar, fallbackDecrypt) : null,
      bio: JsonHelpers.asString(map['bio'] ?? map['intro']),
      banner:
          rawBanner != null ? _buildMediaResource(rawBanner, fallbackDecrypt) : null,
      videoCount: JsonHelpers.asInt(map['videoCount']),
      followerCount: JsonHelpers.asInt(map['followerCount'] ?? map['fanCount']),
      followingCount: JsonHelpers.asInt(
        map['followingCount'] ?? map['focusCount'],
      ),
    );
  }

  /// 自动将旧版同步风格 JS 脚本中的网络与文件宿主调用改写为 `async/await`。
  ///
  /// 跳过注释与字符串字面量，识别直接或间接调用 `httpGet`/`httpPostJson`/
  /// `httpPostForm`/`saveStringToFile`/`saveByteArrayToFile` 的函数并自动注入
  /// `async` 与 `(await ...)` 包装。
  static String rewriteLegacySyncScript(String rawJs) {
    if (rawJs.trim().isEmpty) return rawJs;

    const baseAsyncFns = <String>{
      'httpGet',
      'httpPostJson',
      'httpPostForm',
      'saveStringToFile',
      'saveByteArrayToFile',
    };

    final tokens = _tokenizeJs(rawJs);
    final declaredFunctions = _collectDeclaredFunctions(tokens);

    // 迭代传播分析哪些用户函数内部调用了异步函数
    final asyncFunctions = <String>{...baseAsyncFns};
    var changed = true;
    while (changed) {
      changed = false;
      for (final fn in declaredFunctions) {
        if (asyncFunctions.contains(fn.name)) continue;
        if (_bodyCallsAny(tokens, fn.bodyStartToken, fn.bodyEndToken, asyncFunctions)) {
          asyncFunctions.add(fn.name);
          changed = true;
        }
      }
    }

    // 识别需要插入 `async` 和 `(await ...)` 的文本位置并按倒序替换
    final edits = <_TextEdit>[];

    for (final fn in declaredFunctions) {
      if (asyncFunctions.contains(fn.name) && !fn.alreadyAsync) {
        edits.add(_TextEdit(fn.insertAsyncOffset, fn.insertAsyncOffset, 'async '));
      }
    }

    for (var i = 0; i < tokens.length; i++) {
      final tok = tokens[i];
      if (tok.type != _JsTokType.identifier) continue;
      if (!asyncFunctions.contains(tok.text)) continue;

      // 跳过函数声明名本身、对象属性访问 `obj.httpGet(...)` 或已带 `await`
      final prev = _prevCodeToken(tokens, i);
      final next = _nextCodeToken(tokens, i);
      if (next == null || next.text != '(') continue;
      if (prev != null &&
          (prev.text == 'function' ||
              prev.text == '.' ||
              prev.text == 'await')) {
        continue;
      }
      // 跳过形如 `const httpGet = ...` 的定义左侧
      if (prev != null &&
          (prev.text == 'var' || prev.text == 'let' || prev.text == 'const')) {
        continue;
      }

      // 查找与 `(` 匹配的右括号 `)` 以包裹成 `(await fn(...))`
      final nextIdx = _nextCodeTokenIndex(tokens, i);
      if (nextIdx < 0) continue;
      final closeParenIdx = _findMatchingParen(tokens, nextIdx);
      if (closeParenIdx < 0) continue;

      edits.add(_TextEdit(tok.start, tok.start, '(await '));
      edits.add(_TextEdit(tokens[closeParenIdx].end, tokens[closeParenIdx].end, ')'));
    }

    if (edits.isEmpty) return rawJs;

    // 从后往前应用编辑以保持偏移量不变
    edits.sort((a, b) {
      final cmp = b.start.compareTo(a.start);
      if (cmp != 0) return cmp;
      return b.text.compareTo(a.text);
    });

    var result = rawJs;
    for (final edit in edits) {
      result =
          result.substring(0, edit.start) + edit.text + result.substring(edit.end);
    }
    return result;
  }

  /// 生成 Legacy v1 运行时前置兼容垫片 JS 代码。
  static String buildLegacyBootstrapJs({
    required String userAgent,
    required Map<String, String> initialKv,
  }) {
    final uaJson = jsonEncode(userAgent);
    final kvJson = jsonEncode(initialKv);
    return '''
(function(global) {
  var __YSP_UA = $uaJson;
  var __YSP_KV = $kvJson;
  var __YSP_INIT_RESOLVER = null;

  global.getDeviceUserAgent = function() {
    return __YSP_UA;
  };

  global.printLog = function(msg) {
    if (global.ysp && typeof global.ysp.log === 'function') {
      global.ysp.log('info', String(msg === undefined || msg === null ? '' : msg));
    }
  };

  global.saveStringCache = function(key, val) {
    var k = String(key || '');
    var v = String(val === undefined || val === null ? '' : val);
    __YSP_KV[k] = v;
    if (global.ysp && typeof global.ysp.kvSet === 'function') {
      global.ysp.kvSet(k, v);
    }
  };

  global.saveIntCache = function(key, val) {
    var k = String(key || '');
    var v = String(parseInt(val, 10) || 0);
    __YSP_KV[k] = v;
    if (global.ysp && typeof global.ysp.kvSet === 'function') {
      global.ysp.kvSet(k, v);
    }
  };

  global.readStringCache = function(key) {
    var k = String(key || '');
    return Object.prototype.hasOwnProperty.call(__YSP_KV, k) ? String(__YSP_KV[k]) : '';
  };

  global.readIntCache = function(key) {
    var k = String(key || '');
    if (!Object.prototype.hasOwnProperty.call(__YSP_KV, k)) return 0;
    var parsed = parseInt(__YSP_KV[k], 10);
    return isNaN(parsed) ? 0 : parsed;
  };

  // 纯 JS UTF-8 与 Base64 编解码实现，保证旧版同步调用立即可用
  function __utf8Encode(str) {
    var bytes = [];
    for (var i = 0; i < str.length; i++) {
      var c = str.charCodeAt(i);
      if (c < 0x80) {
        bytes.push(c);
      } else if (c < 0x800) {
        bytes.push(0xC0 | (c >> 6), 0x80 | (c & 0x3F));
      } else if (c >= 0xD800 && c <= 0xDBFF && i + 1 < str.length) {
        var c2 = str.charCodeAt(++i);
        var cp = 0x10000 + (((c & 0x3FF) << 10) | (c2 & 0x3FF));
        bytes.push(
          0xF0 | (cp >> 18),
          0x80 | ((cp >> 12) & 0x3F),
          0x80 | ((cp >> 6) & 0x3F),
          0x80 | (cp & 0x3F)
        );
      } else {
        bytes.push(0xE0 | (c >> 12), 0x80 | ((c >> 6) & 0x3F), 0x80 | (c & 0x3F));
      }
    }
    return bytes;
  }

  function __utf8Decode(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; ) {
      var b0 = bytes[i++];
      if (b0 < 0x80) {
        out += String.fromCharCode(b0);
      } else if ((b0 & 0xE0) === 0xC0 && i < bytes.length) {
        var b1 = bytes[i++];
        out += String.fromCharCode(((b0 & 0x1F) << 6) | (b1 & 0x3F));
      } else if ((b0 & 0xF0) === 0xE0 && i + 1 < bytes.length) {
        var b1 = bytes[i++], b2 = bytes[i++];
        out += String.fromCharCode(((b0 & 0x0F) << 12) | ((b1 & 0x3F) << 6) | (b2 & 0x3F));
      } else if ((b0 & 0xF8) === 0xF0 && i + 2 < bytes.length) {
        var b1 = bytes[i++], b2 = bytes[i++], b3 = bytes[i++];
        var cp = (((b0 & 0x07) << 18) | ((b1 & 0x3F) << 12) | ((b2 & 0x3F) << 6) | (b3 & 0x3F)) - 0x10000;
        out += String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
      }
    }
    return out;
  }

  var __B64_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  function __b64EncodeBytes(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; i += 3) {
      var a = bytes[i];
      var b = i + 1 < bytes.length ? bytes[i + 1] : 0;
      var c = i + 2 < bytes.length ? bytes[i + 2] : 0;
      var triple = (a << 16) | (b << 8) | c;
      out += __B64_CHARS[(triple >> 18) & 63];
      out += __B64_CHARS[(triple >> 12) & 63];
      out += (i + 1 < bytes.length) ? __B64_CHARS[(triple >> 6) & 63] : '=';
      out += (i + 2 < bytes.length) ? __B64_CHARS[triple & 63] : '=';
    }
    return out;
  }

  function __b64DecodeBytes(str) {
    var clean = String(str || '').replace(/[^A-Za-z0-9+/=_-]/g, '').replace(/-/g, '+').replace(/_/g, '/');
    var out = [];
    for (var i = 0; i < clean.length; i += 4) {
      var e1 = __B64_CHARS.indexOf(clean[i]);
      var e2 = __B64_CHARS.indexOf(clean[i + 1]);
      var e3 = clean[i + 2] === '=' || i + 2 >= clean.length ? -1 : __B64_CHARS.indexOf(clean[i + 2]);
      var e4 = clean[i + 3] === '=' || i + 3 >= clean.length ? -1 : __B64_CHARS.indexOf(clean[i + 3]);
      if (e1 < 0 || e2 < 0) break;
      var n = (e1 << 18) | (e2 << 12) | ((e3 >= 0 ? e3 : 0) << 6) | (e4 >= 0 ? e4 : 0);
      out.push((n >> 16) & 0xFF);
      if (e3 >= 0) out.push((n >> 8) & 0xFF);
      if (e4 >= 0) out.push(n & 0xFF);
    }
    return out;
  }

  global.base64Encode = function(str) {
    return __b64EncodeBytes(__utf8Encode(String(str || '')));
  };
  global.base64Decode = function(str) {
    try { return __utf8Decode(__b64DecodeBytes(str)); } catch (e) { return ''; }
  };
  global.base64BytesToStr = function(str) {
    return global.base64Decode(str);
  };

  // 纯 JS 同步 MD5 实现
  global.getMd5 = function(input) {
    var x = __utf8Encode(String(input || ''));
    var bitLen = x.length * 8;
    x.push(0x80);
    while ((x.length % 64) !== 56) x.push(0);
    for (var i = 0; i < 8; i++) {
      x.push((i < 4 ? (bitLen >>> (i * 8)) : (Math.floor(bitLen / 4294967296) >>> ((i - 4) * 8))) & 0xFF);
    }
    var a = 0x67452301, b = 0xefcdab89, c = 0x98badcfe, d = 0x10325476;
    var s = [
      7,12,17,22,7,12,17,22,7,12,17,22,7,12,17,22,
      5,9,14,20,5,9,14,20,5,9,14,20,5,9,14,20,
      4,11,16,23,4,11,16,23,4,11,16,23,4,11,16,23,
      6,10,15,21,6,10,15,21,6,10,15,21,6,10,15,21
    ];
    var K = [];
    for (var ki = 0; ki < 64; ki++) K[ki] = Math.floor(Math.abs(Math.sin(ki + 1)) * 4294967296) | 0;
    function add(p, q) { return (p + q) | 0; }
    function rol(n, bits) { return (n << bits) | (n >>> (32 - bits)); }
    for (var off = 0; off < x.length; off += 64) {
      var M = [];
      for (var j = 0; j < 16; j++) {
        var idx = off + j * 4;
        M[j] = x[idx] | (x[idx + 1] << 8) | (x[idx + 2] << 16) | (x[idx + 3] << 24);
      }
      var A = a, B = b, C = c, D = d;
      for (var k = 0; k < 64; k++) {
        var F, g;
        if (k < 16) { F = (B & C) | ((~B) & D); g = k; }
        else if (k < 32) { F = (D & B) | ((~D) & C); g = (5 * k + 1) % 16; }
        else if (k < 48) { F = B ^ C ^ D; g = (3 * k + 5) % 16; }
        else { F = C ^ (B | (~D)); g = (7 * k) % 16; }
        var temp = D;
        D = C;
        C = B;
        B = add(B, rol(add(add(A, F), add(K[k], M[g])), s[k]));
        A = temp;
      }
      a = add(a, A); b = add(b, B); c = add(c, C); d = add(d, D);
    }
    function hexLE(n) {
      var h = '';
      for (var i = 0; i < 4; i++) {
        h += ((n >>> (i * 8)) & 0xFF).toString(16).padStart(2, '0');
      }
      return h;
    }
    return hexLE(a) + hexLE(b) + hexLE(c) + hexLE(d);
  };

  // 纯 JS 同步 AES-128/192/256 CBC/ECB PKCS7 实现
  var __SBOX = [
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16
  ];
  var __INV_SBOX = [];
  for (var si = 0; si < 256; si++) __INV_SBOX[__SBOX[si]] = si;
  var __RCON = [0x01,0x02,0x04,0x08,0x10,0x20,0x40,0x80,0x1b,0x36];
  function __xtime(a) { return ((a << 1) ^ ((a & 0x80) ? 0x1b : 0)) & 0xff; }
  function __mul(a, b) {
    var p = 0;
    for (var i = 0; i < 8; i++) {
      if (b & 1) p ^= a;
      a = __xtime(a);
      b >>= 1;
    }
    return p;
  }
  function __expandKey(key) {
    var nk = key.length >> 2;
    var nr = nk + 6;
    var w = [];
    for (var i = 0; i < nk; i++) {
      w[i] = [key[4*i], key[4*i+1], key[4*i+2], key[4*i+3]];
    }
    for (var i = nk; i < 4 * (nr + 1); i++) {
      var temp = w[i - 1].slice();
      if (i % nk === 0) {
        temp = [__SBOX[temp[1]] ^ __RCON[(i / nk) - 1], __SBOX[temp[2]], __SBOX[temp[3]], __SBOX[temp[0]]];
      } else if (nk > 6 && i % nk === 4) {
        temp = [__SBOX[temp[0]], __SBOX[temp[1]], __SBOX[temp[2]], __SBOX[temp[3]]];
      }
      w[i] = [w[i-nk][0]^temp[0], w[i-nk][1]^temp[1], w[i-nk][2]^temp[2], w[i-nk][3]^temp[3]];
    }
    return { w: w, nr: nr };
  }
  function __addRoundKey(s, w, round) {
    for (var c = 0; c < 4; c++) {
      for (var r = 0; r < 4; r++) s[r][c] ^= w[round * 4 + c][r];
    }
  }
  function __aesEncBlock(input, exp) {
    var s = [[],[],[],[]];
    for (var i = 0; i < 16; i++) s[i % 4][i >> 2] = input[i];
    __addRoundKey(s, exp.w, 0);
    for (var rnd = 1; rnd <= exp.nr; rnd++) {
      for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) s[r][c] = __SBOX[s[r][c]];
      var t1 = s[1][0]; s[1][0]=s[1][1]; s[1][1]=s[1][2]; s[1][2]=s[1][3]; s[1][3]=t1;
      var t20=s[2][0],t21=s[2][1]; s[2][0]=s[2][2]; s[2][1]=s[2][3]; s[2][2]=t20; s[2][3]=t21;
      var t3 = s[3][3]; s[3][3]=s[3][2]; s[3][2]=s[3][1]; s[3][1]=s[3][0]; s[3][0]=t3;
      if (rnd < exp.nr) {
        for (var c = 0; c < 4; c++) {
          var a0=s[0][c],a1=s[1][c],a2=s[2][c],a3=s[3][c];
          s[0][c] = __mul(a0,2)^__mul(a1,3)^a2^a3;
          s[1][c] = a0^__mul(a1,2)^__mul(a2,3)^a3;
          s[2][c] = a0^a1^__mul(a2,2)^__mul(a3,3);
          s[3][c] = __mul(a0,3)^a1^a2^__mul(a3,2);
        }
      }
      __addRoundKey(s, exp.w, rnd);
    }
    var out = [];
    for (var i = 0; i < 16; i++) out[i] = s[i % 4][i >> 2];
    return out;
  }
  function __aesDecBlock(input, exp) {
    var s = [[],[],[],[]];
    for (var i = 0; i < 16; i++) s[i % 4][i >> 2] = input[i];
    __addRoundKey(s, exp.w, exp.nr);
    for (var rnd = exp.nr - 1; rnd >= 0; rnd--) {
      var t1 = s[1][3]; s[1][3]=s[1][2]; s[1][2]=s[1][1]; s[1][1]=s[1][0]; s[1][0]=t1;
      var t20=s[2][0],t21=s[2][1]; s[2][0]=s[2][2]; s[2][1]=s[2][3]; s[2][2]=t20; s[2][3]=t21;
      var t3 = s[3][0]; s[3][0]=s[3][1]; s[3][1]=s[3][2]; s[3][2]=s[3][3]; s[3][3]=t3;
      for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) s[r][c] = __INV_SBOX[s[r][c]];
      __addRoundKey(s, exp.w, rnd);
      if (rnd > 0) {
        for (var c = 0; c < 4; c++) {
          var a0=s[0][c],a1=s[1][c],a2=s[2][c],a3=s[3][c];
          s[0][c] = __mul(a0,14)^__mul(a1,11)^__mul(a2,13)^__mul(a3,9);
          s[1][c] = __mul(a0,9)^__mul(a1,14)^__mul(a2,11)^__mul(a3,13);
          s[2][c] = __mul(a0,13)^__mul(a1,9)^__mul(a2,14)^__mul(a3,11);
          s[3][c] = __mul(a0,11)^__mul(a1,13)^__mul(a2,9)^__mul(a3,14);
        }
      }
    }
    var out = [];
    for (var i = 0; i < 16; i++) out[i] = s[i % 4][i >> 2];
    return out;
  }
  function __fitBytes(arr, len) {
    var out = [];
    for (var i = 0; i < len; i++) out.push(i < arr.length ? arr[i] : 0);
    return out;
  }
  function __normAesKey(keyStr) {
    var kb = __utf8Encode(String(keyStr || ''));
    if (kb.length <= 16) return __fitBytes(kb, 16);
    if (kb.length <= 24) return __fitBytes(kb, 24);
    return __fitBytes(kb, 32);
  }
  global.aesEncode = function(plain, key, transformation, iv) {
    try {
      var data = __utf8Encode(String(plain || ''));
      var padLen = 16 - (data.length % 16);
      for (var p = 0; p < padLen; p++) data.push(padLen);
      var exp = __expandKey(__normAesKey(key));
      var isEcb = String(transformation || '').toUpperCase().indexOf('ECB') >= 0;
      var prev = __fitBytes(__utf8Encode(String(iv || '')), 16);
      var out = [];
      for (var off = 0; off < data.length; off += 16) {
        var blk = data.slice(off, off + 16);
        if (!isEcb) for (var j = 0; j < 16; j++) blk[j] ^= prev[j];
        var enc = __aesEncBlock(blk, exp);
        if (!isEcb) prev = enc;
        for (var j = 0; j < 16; j++) out.push(enc[j]);
      }
      return __b64EncodeBytes(out);
    } catch (e) { return ''; }
  };
  global.aesDecode = function(cipherB64, key, transformation, iv) {
    try {
      var data = __b64DecodeBytes(String(cipherB64 || ''));
      if (data.length === 0 || data.length % 16 !== 0) return '';
      var exp = __expandKey(__normAesKey(key));
      var isEcb = String(transformation || '').toUpperCase().indexOf('ECB') >= 0;
      var prev = __fitBytes(__utf8Encode(String(iv || '')), 16);
      var out = [];
      for (var off = 0; off < data.length; off += 16) {
        var blk = data.slice(off, off + 16);
        var dec = __aesDecBlock(blk, exp);
        if (!isEcb) {
          for (var j = 0; j < 16; j++) dec[j] ^= prev[j];
          prev = blk;
        }
        for (var j = 0; j < 16; j++) out.push(dec[j]);
      }
      var pad = out[out.length - 1];
      if (pad > 0 && pad <= 16 && out.length >= pad) {
        out = out.slice(0, out.length - pad);
      }
      return __utf8Decode(out);
    } catch (e) { return ''; }
  };

  function __parseHeaderJson(raw) {
    if (!raw) return {};
    if (typeof raw === 'object') return raw;
    try { return JSON.parse(String(raw)); } catch (e) { return {}; }
  }

  global.httpGet = async function(url, headersJson) {
    var res = await global.ysp.httpGet(String(url || ''), __parseHeaderJson(headersJson));
    return JSON.stringify({
      code: res && res.statusCode !== undefined ? res.statusCode : -1,
      headers: res && res.headers ? JSON.stringify(res.headers) : '',
      body: res && res.body !== undefined ? String(res.body) : ''
    });
  };

  global.httpPostJson = async function(url, headersJson, jsonBody) {
    var res = await global.ysp.httpPostJson(
      String(url || ''),
      jsonBody === undefined || jsonBody === null ? '' : jsonBody,
      __parseHeaderJson(headersJson)
    );
    return JSON.stringify({
      code: res && res.statusCode !== undefined ? res.statusCode : -1,
      headers: res && res.headers ? JSON.stringify(res.headers) : '',
      body: res && res.body !== undefined ? String(res.body) : ''
    });
  };

  global.httpPostForm = async function(url, headersJson, formJson) {
    var res = await global.ysp.httpPostForm(
      String(url || ''),
      __parseHeaderJson(formJson),
      __parseHeaderJson(headersJson)
    );
    return JSON.stringify({
      code: res && res.statusCode !== undefined ? res.statusCode : -1,
      headers: res && res.headers ? JSON.stringify(res.headers) : '',
      body: res && res.body !== undefined ? String(res.body) : ''
    });
  };

  global.saveStringToFile = async function(fileName, content) {
    return await global.ysp.saveFile(String(fileName || ''), String(content || ''));
  };

  global.saveByteArrayToFile = async function(fileName, bytesJson) {
    return await global.ysp.saveFile(String(fileName || ''), String(bytesJson || ''));
  };

  global.initResult = function(state) {
    if (__YSP_INIT_RESOLVER) {
      var resolve = __YSP_INIT_RESOLVER;
      __YSP_INIT_RESOLVER = null;
      resolve(Boolean(state));
    }
  };

  global.httpQuick = function(urls, headersJson) {
    var list = String(urls || '').split('##').filter(function(u) { return u && u.trim(); });
    global.ysp.httpRace(list, __parseHeaderJson(headersJson)).then(function(fastest) {
      if (typeof global.onHttpQuickResult === 'function') {
        global.onHttpQuickResult(fastest);
      }
    });
  };

  global.showGetCookieDialog = function(url, param, saveKey) {
    global.printLog('桌面或无头沙盒跳过交互式 Cookie 弹窗: ' + saveKey);
  };

  global.showWebUrlDialog = function(url, param, saveKey) {
    global.printLog('桌面或无头沙盒跳过交互式网页弹窗: ' + saveKey);
  };

  global.__yspRunLegacyInit = async function(deviceId) {
    if (typeof global.initModel !== 'function') return true;
    var done = new Promise(function(resolve) {
      __YSP_INIT_RESOLVER = resolve;
      setTimeout(function() {
        if (__YSP_INIT_RESOLVER) {
          var r = __YSP_INIT_RESOLVER;
          __YSP_INIT_RESOLVER = null;
          r(true);
        }
      }, 4000);
    });
    var ret = global.initModel(deviceId || 'ysp_v2');
    if (ret && typeof ret.then === 'function') {
      await ret;
    }
    return await done;
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
''';
  }

  static ContentSection _convertModuleBeanItem(
    Map<String, dynamic> map,
    SourceManifest source,
    int index,
  ) {
    final tabInfo = map['tabInfo'] is Map
        ? JsonHelpers.asMap(map['tabInfo'])
        : const <String, dynamic>{};
    final moreMap = map['more'] is Map
        ? JsonHelpers.asMap(map['more'])
        : const <String, dynamic>{};

    final id = JsonHelpers.asString(
      tabInfo['id'] ?? moreMap['id'],
      fallback: 'section_$index',
    );
    final title = JsonHelpers.asNullableString(
      tabInfo['title'] ?? moreMap['title'],
    );
    final moreTarget = moreMap.isNotEmpty
        ? PageTarget(
            type: JsonHelpers.asString(moreMap['type'], fallback: 'category'),
            id: JsonHelpers.asString(moreMap['id']),
            title: JsonHelpers.asNullableString(moreMap['title']),
          )
        : null;

    final rawList = map['list'];
    final items = <MediaItem>[];
    if (rawList is List) {
      for (final rawItem in rawList) {
        if (rawItem is Map) {
          items.add(_convertOpenItem(JsonHelpers.asMap(rawItem), source));
        }
      }
    }

    final cacheDurationMin = JsonHelpers.asInt(map['cacheDuration']);
    return ContentSection(
      id: id,
      title: title,
      layoutHint: _mapItemStyleLayout(map['config']),
      moreTarget: moreTarget,
      items: items,
      cacheTtlSec: cacheDurationMin > 0 ? cacheDurationMin * 60 : 0,
    );
  }

  static MediaItem _convertOpenItem(
    Map<String, dynamic> map,
    SourceManifest source,
  ) {
    final fallbackDecrypt = extractConfiguredDecrypt(source);
    final rawCover = JsonHelpers.asNullableString(map['cover']);
    final cover =
        rawCover != null ? _buildMediaResource(rawCover, fallbackDecrypt) : null;

    final rawAvatar = JsonHelpers.asNullableString(
      map['userAvatar'] ?? map['creatorAvatar'],
    );
    final avatar = rawAvatar != null
        ? _buildMediaResource(rawAvatar, fallbackDecrypt)
        : null;

    final width = JsonHelpers.asNullableDouble(map['width']);
    final height = JsonHelpers.asNullableDouble(map['height']);
    final aspectRatio = (width != null && height != null && height > 0)
        ? width / height
        : JsonHelpers.asNullableDouble(map['aspectRatio']);

    final rawPlayUrl = JsonHelpers.asNullableString(map['playUrl']);
    final ruleUrl = JsonHelpers.asNullableString(map['ruleUrl']);
    final rulePattern = JsonHelpers.asNullableString(map['rule']);

    PlayableStream? playStream;
    if (rawPlayUrl != null) {
      playStream = _buildPlayableStream(rawPlayUrl, fallbackDecrypt);
    } else if (ruleUrl != null) {
      playStream = PlayableStream(
        url: '',
        sniff: SniffSpec(
          pageUrl: ruleUrl,
          urlPattern: rulePattern ?? r'\.(m3u8|mp4|flv|mpd)(\?|$)',
        ),
      );
    }

    final rawTags = map['tags'];
    final tags = <PageTarget>[];
    if (rawTags is List) {
      for (final t in rawTags) {
        if (t is Map) {
          final tm = JsonHelpers.asMap(t);
          tags.add(
            PageTarget(
              type: JsonHelpers.asString(tm['type'], fallback: 'tag'),
              id: JsonHelpers.asString(tm['id']),
              title: JsonHelpers.asNullableString(tm['title']),
            ),
          );
        } else if (t is String && t.trim().isNotEmpty) {
          tags.add(PageTarget(type: 'tag', id: t, title: t));
        }
      }
    }

    PageTarget? detailTarget;
    if (map['videoDetail'] is Map) {
      final d = JsonHelpers.asMap(map['videoDetail']);
      detailTarget = PageTarget(
        type: JsonHelpers.asString(d['type'], fallback: 'detail'),
        id: JsonHelpers.asString(d['id']),
        title: JsonHelpers.asNullableString(d['title']),
        extra: {if (map['params'] != null) 'params': map['params']},
      );
    }

    PageTarget? nextTarget;
    if (map['nextPage'] is Map) {
      final n = JsonHelpers.asMap(map['nextPage']);
      nextTarget = PageTarget(
        type: JsonHelpers.asString(n['type'], fallback: 'category'),
        id: JsonHelpers.asString(n['id']),
        title: JsonHelpers.asNullableString(n['title']),
      );
    }

    final extra = <String, dynamic>{
      if (map['params'] != null) 'params': map['params'],
      if (map['extra'] is Map) ...JsonHelpers.asMap(map['extra']),
    };

    return MediaItem(
      id: JsonHelpers.asString(map['videoId'] ?? map['id']),
      sourceId: source.id,
      title: JsonHelpers.asString(map['title']),
      subtitle: JsonHelpers.asNullableString(map['info'] ?? map['subtitle']),
      cover: cover,
      aspectRatio: aspectRatio,
      score: JsonHelpers.asNullableString(map['score']),
      durationSec: JsonHelpers.asNullableInt(map['duration'] ?? map['durationSec']),
      durationText: JsonHelpers.asNullableString(
        map['durationStr'] ?? map['durationText'],
      ),
      likeCount: JsonHelpers.asNullableInt(map['likeCount']),
      updatedAt: JsonHelpers.asNullableString(
        map['updateAt'] ?? map['updatedAt'],
      ),
      tags: tags,
      creatorId: JsonHelpers.asNullableString(map['userId'] ?? map['creatorId']),
      creatorName: JsonHelpers.asNullableString(
        map['userName'] ?? map['creatorName'],
      ),
      creatorAvatar: avatar,
      hasCreatorPage: JsonHelpers.asBool(
        map['hasWorkPage'] ?? map['hasCreatorPage'],
      ),
      playStream: playStream,
      detailTarget: detailTarget,
      nextTarget: nextTarget,
      canDownload: JsonHelpers.asBool(
        map['hasDownload'] ?? map['canDownload'],
        fallback: true,
      ),
      isShortVideo: playStream != null && detailTarget == null,
      extra: extra,
    );
  }

  static MediaResource _buildMediaResource(
    String rawUrl,
    MediaDecryptSpec? fallbackDecrypt,
  ) {
    final parsed = parseLegacyResourceUrl(
      rawUrl,
      fallbackDecrypt: fallbackDecrypt,
    );
    return MediaResource(
      url: parsed.cleanUrl,
      headers: parsed.headers,
      decrypt: parsed.decrypt,
    );
  }

  static PlayableStream _buildPlayableStream(
    String rawUrl,
    MediaDecryptSpec? fallbackDecrypt,
  ) {
    final parsed = parseLegacyResourceUrl(
      rawUrl,
      fallbackDecrypt: fallbackDecrypt,
    );
    return PlayableStream(
      url: parsed.cleanUrl,
      format: UrlTemplate.inferStreamFormat(parsed.cleanUrl),
      headers: parsed.headers,
      decrypt: parsed.decrypt,
    );
  }

  static LayoutHint _mapItemStyleLayout(Object? rawConfig) {
    if (rawConfig is! Map) return LayoutHint.posterGrid;
    final cfg = JsonHelpers.asMap(rawConfig);
    if (JsonHelpers.asBool(cfg['isFlowLayout'])) {
      return LayoutHint.waterfall;
    }
    final spanCount = JsonHelpers.asInt(cfg['spanCount'], fallback: 2);
    final scale = JsonHelpers.asNullableDouble(cfg['scale']) ?? 1.0;
    if (spanCount == 1) {
      return scale > 1.2 ? LayoutHint.landscapeGrid : LayoutHint.shortFeed;
    }
    if (scale > 1.2) return LayoutHint.landscapeGrid;
    return LayoutHint.posterGrid;
  }

  static Map<String, String> _decodeLegacyHeadersParam(String rawHeaderVal) {
    try {
      final urlDecodedParam = _safeUrlDecode(rawHeaderVal);
      final normalizedB64 = base64.normalize(
        urlDecodedParam.replaceAll('-', '+').replaceAll('_', '/'),
      );
      final jsonText = utf8.decode(base64Decode(normalizedB64));
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) return const {};
      final result = <String, String>{};
      decoded.forEach((k, v) {
        if (k == null || v == null) return;
        final key = _safeUrlDecode(k.toString()).trim();
        final value = _safeUrlDecode(v.toString());
        if (key.isNotEmpty) {
          result[key] = value;
        }
      });
      return result;
    } on Object {
      return const {};
    }
  }

  static String _safeUrlDecode(String input) {
    try {
      return Uri.decodeComponent(input);
    } on ArgumentError {
      return input;
    }
  }

  static dynamic _decodeDynamic(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      try {
        return jsonDecode(trimmed);
      } on FormatException {
        return null;
      }
    }
    return raw;
  }

  static Map<String, dynamic> _decodeJsonMap(dynamic raw) {
    final decoded = _decodeDynamic(raw);
    if (decoded is Map) {
      return JsonHelpers.asMap(decoded);
    }
    return const {};
  }

  // ==================== 词法级 JS async/await 自动转换工具 ====================

  static List<_JsToken> _tokenizeJs(String code) {
    final tokens = <_JsToken>[];
    var i = 0;
    final len = code.length;
    while (i < len) {
      final ch = code[i];

      // 跳过空白
      if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r') {
        i++;
        continue;
      }

      // 跳过单行注释
      if (ch == '/' && i + 1 < len && code[i + 1] == '/') {
        i += 2;
        while (i < len && code[i] != '\n') {
          i++;
        }
        continue;
      }

      // 跳过多行注释
      if (ch == '/' && i + 1 < len && code[i + 1] == '*') {
        i += 2;
        while (i + 1 < len && !(code[i] == '*' && code[i + 1] == '/')) {
          i++;
        }
        i += 2;
        continue;
      }

      // 跳过字符串与模板字符串
      if (ch == "'" || ch == '"' || ch == '`') {
        final quote = ch;
        final start = i++;
        while (i < len) {
          if (code[i] == r'\') {
            i += 2;
            continue;
          }
          if (code[i] == quote) {
            i++;
            break;
          }
          i++;
        }
        tokens.add(_JsToken(_JsTokType.string, code.substring(start, i), start, i));
        continue;
      }

      // 标识符或关键字
      if (_isIdentStart(ch)) {
        final start = i++;
        while (i < len && _isIdentPart(code[i])) {
          i++;
        }
        tokens.add(
          _JsToken(_JsTokType.identifier, code.substring(start, i), start, i),
        );
        continue;
      }

      // 符号
      tokens.add(_JsToken(_JsTokType.symbol, ch, i, i + 1));
      i++;
    }
    return tokens;
  }

  static List<_JsFuncDecl> _collectDeclaredFunctions(List<_JsToken> tokens) {
    final list = <_JsFuncDecl>[];
    for (var i = 0; i < tokens.length; i++) {
      final tok = tokens[i];
      if (tok.type == _JsTokType.identifier && tok.text == 'function') {
        final prev = _prevCodeToken(tokens, i);
        final alreadyAsync = prev != null && prev.text == 'async';

        // 形态：function foo(...) { ... }
        final nameTok = _nextCodeToken(tokens, i);
        if (nameTok != null &&
            nameTok.type == _JsTokType.identifier &&
            nameTok.text != '(') {
          final nameIdx = _nextCodeTokenIndex(tokens, i);
          final parenOpenIdx = _nextCodeTokenIndex(tokens, nameIdx);
          if (parenOpenIdx >= 0 && tokens[parenOpenIdx].text == '(') {
            final parenCloseIdx = _findMatchingParen(tokens, parenOpenIdx);
            if (parenCloseIdx >= 0) {
              final braceOpenIdx = _nextCodeTokenIndex(tokens, parenCloseIdx);
              if (braceOpenIdx >= 0 && tokens[braceOpenIdx].text == '{') {
                final braceCloseIdx = _findMatchingBrace(tokens, braceOpenIdx);
                if (braceCloseIdx >= 0) {
                  list.add(
                    _JsFuncDecl(
                      name: nameTok.text,
                      alreadyAsync: alreadyAsync,
                      insertAsyncOffset: tok.start,
                      bodyStartToken: braceOpenIdx,
                      bodyEndToken: braceCloseIdx,
                    ),
                  );
                }
              }
            }
          }
          continue;
        }

        // 形态：var foo = function(...) { ... }
        if (prev != null && prev.text == '=') {
          final prevIdx = _prevCodeTokenIndex(tokens, i);
          final varNameTok =
              prevIdx > 0 ? _prevCodeToken(tokens, prevIdx) : null;
          final parenOpenIdx = _nextCodeTokenIndex(tokens, i);
          if (varNameTok != null &&
              varNameTok.type == _JsTokType.identifier &&
              parenOpenIdx >= 0 &&
              tokens[parenOpenIdx].text == '(') {
            final parenCloseIdx = _findMatchingParen(tokens, parenOpenIdx);
            if (parenCloseIdx >= 0) {
              final braceOpenIdx = _nextCodeTokenIndex(tokens, parenCloseIdx);
              if (braceOpenIdx >= 0 && tokens[braceOpenIdx].text == '{') {
                final braceCloseIdx = _findMatchingBrace(tokens, braceOpenIdx);
                if (braceCloseIdx >= 0) {
                  list.add(
                    _JsFuncDecl(
                      name: varNameTok.text,
                      alreadyAsync: alreadyAsync,
                      insertAsyncOffset: tok.start,
                      bodyStartToken: braceOpenIdx,
                      bodyEndToken: braceCloseIdx,
                    ),
                  );
                }
              }
            }
          }
        }
      }
    }
    return list;
  }

  static bool _bodyCallsAny(
    List<_JsToken> tokens,
    int startIdx,
    int endIdx,
    Set<String> targets,
  ) {
    for (var i = startIdx + 1; i < endIdx; i++) {
      final tok = tokens[i];
      if (tok.type == _JsTokType.identifier && targets.contains(tok.text)) {
        final next = _nextCodeToken(tokens, i);
        if (next != null && next.text == '(') {
          return true;
        }
      }
    }
    return false;
  }

  static int _findMatchingParen(List<_JsToken> tokens, int openIdx) {
    var depth = 0;
    for (var i = openIdx; i < tokens.length; i++) {
      if (tokens[i].text == '(') {
        depth++;
      } else if (tokens[i].text == ')') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static int _findMatchingBrace(List<_JsToken> tokens, int openIdx) {
    var depth = 0;
    for (var i = openIdx; i < tokens.length; i++) {
      if (tokens[i].text == '{') {
        depth++;
      } else if (tokens[i].text == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  static _JsToken? _prevCodeToken(List<_JsToken> tokens, int idx) {
    return idx > 0 ? tokens[idx - 1] : null;
  }

  static int _prevCodeTokenIndex(List<_JsToken> tokens, int idx) {
    return idx > 0 ? idx - 1 : -1;
  }

  static _JsToken? _nextCodeToken(List<_JsToken> tokens, int idx) {
    return idx + 1 < tokens.length ? tokens[idx + 1] : null;
  }

  static int _nextCodeTokenIndex(List<_JsToken> tokens, int idx) {
    return idx + 1 < tokens.length ? idx + 1 : -1;
  }

  static bool _isIdentStart(String ch) {
    final c = ch.codeUnitAt(0);
    return (c >= 65 && c <= 90) ||
        (c >= 97 && c <= 122) ||
        c == 95 ||
        c == 36;
  }

  static bool _isIdentPart(String ch) {
    final c = ch.codeUnitAt(0);
    return _isIdentStart(ch) || (c >= 48 && c <= 57);
  }
}

enum _JsTokType { identifier, string, symbol }

class _JsToken {
  const _JsToken(this.type, this.text, this.start, this.end);
  final _JsTokType type;
  final String text;
  final int start;
  final int end;
}

class _JsFuncDecl {
  const _JsFuncDecl({
    required this.name,
    required this.alreadyAsync,
    required this.insertAsyncOffset,
    required this.bodyStartToken,
    required this.bodyEndToken,
  });

  final String name;
  final bool alreadyAsync;
  final int insertAsyncOffset;
  final int bodyStartToken;
  final int bodyEndToken;
}

class _TextEdit {
  const _TextEdit(this.start, this.end, this.text);
  final int start;
  final int end;
  final String text;
}
