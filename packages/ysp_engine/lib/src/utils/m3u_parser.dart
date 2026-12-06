import 'dart:convert';

import 'package:ysp_protocol/ysp_protocol.dart';

import 'url_template.dart';

/// M3U 频道条目模型。
class M3uChannel {
  const M3uChannel({
    required this.id,
    required this.title,
    required this.url,
    this.group = '默认分组',
    this.logo,
    this.tvgId,
    this.tvgName,
    this.headers = const {},
  });

  /// 频道唯一 ID。
  final String id;

  /// 频道展示标题。
  final String title;

  /// 频道播放流地址。
  final String url;

  /// 所属分组名。
  final String group;

  /// 台标图片 URL。
  final String? logo;

  /// EPG 频道标识。
  final String? tvgId;

  /// EPG 频道名。
  final String? tvgName;

  /// 附带请求头（来自 EXTVLCOPT / KODIPROP / 竖线参数）。
  final Map<String, String> headers;
}

/// 解析后的完整 M3U 播放列表模型。
class M3uPlaylist {
  const M3uPlaylist({
    required this.title,
    required this.channels,
    required this.groups,
    this.epgUrl,
  });

  /// 播放列表标题。
  final String title;

  /// 频道列表。
  final List<M3uChannel> channels;

  /// 去重且保序的分组列表。
  final List<String> groups;

  /// 可选 EPG 节目单地址。
  final String? epgUrl;
}

/// 标准 `#EXTM3U` / `#EXTINF` 播放列表解析器。
abstract final class M3uParser {
  static final RegExp _attrPattern = RegExp(
    r'([a-zA-Z0-9_-]+)\s*=\s*"([^"]*)"',
  );

  /// 判断文本是否为 M3U 播放列表内容。
  static bool looksLikeM3u(String content) {
    final trimmed = content.trimLeft();
    return trimmed.startsWith('#EXTM3U') || trimmed.contains('#EXTINF:');
  }

  /// 解析 M3U 文本为结构化 [M3uPlaylist]。
  static M3uPlaylist parse(String content, {String? baseUrl}) {
    final lines = const LineSplitter().convert(content);
    final channels = <M3uChannel>[];
    final groups = <String>[];
    final groupSet = <String>{};

    String playlistTitle = '直播频道';
    String? epgUrl;

    String? pendingTitle;
    String pendingGroup = '默认分组';
    String? pendingLogo;
    String? pendingTvgId;
    String? pendingTvgName;
    final pendingHeaders = <String, String>{};
    var hasPendingMeta = false;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#EXTM3U')) {
        final attrs = _parseAttributes(line);
        epgUrl ??= attrs['x-tvg-url'] ?? attrs['url-tvg'];
        final titleAttr = attrs['title'] ?? attrs['name'];
        if (titleAttr != null && titleAttr.isNotEmpty) {
          playlistTitle = titleAttr;
        }
        continue;
      }

      if (line.startsWith('#EXTINF:')) {
        hasPendingMeta = true;
        final body = line.substring('#EXTINF:'.length);
        final commaIdx = _findTitleSeparatorIndex(body);
        final headerPart = commaIdx >= 0 ? body.substring(0, commaIdx) : body;
        final titlePart = commaIdx >= 0 ? body.substring(commaIdx + 1).trim() : '';

        final attrs = _parseAttributes(headerPart);
        pendingGroup = _firstNonEmpty([
          attrs['group-title'],
          attrs['group'],
        ]) ??
            '默认分组';
        pendingLogo = _firstNonEmpty([
          attrs['tvg-logo'],
          attrs['logo'],
        ]);
        pendingTvgId = _firstNonEmpty([attrs['tvg-id']]);
        pendingTvgName = _firstNonEmpty([attrs['tvg-name']]);
        pendingTitle = titlePart.isNotEmpty
            ? titlePart
            : (pendingTvgName ?? pendingTvgId ?? '频道 ${channels.length + 1}');
        continue;
      }

      if (line.startsWith('#EXTGRP:')) {
        final grp = line.substring('#EXTGRP:'.length).trim();
        if (grp.isNotEmpty) {
          pendingGroup = grp;
        }
        continue;
      }

      if (line.startsWith('#EXTVLCOPT:')) {
        final opt = line.substring('#EXTVLCOPT:'.length).trim();
        final eqIdx = opt.indexOf('=');
        if (eqIdx > 0) {
          final k = opt.substring(0, eqIdx).trim().toLowerCase();
          final v = opt.substring(eqIdx + 1).trim();
          if (k == 'http-user-agent' && v.isNotEmpty) {
            pendingHeaders['User-Agent'] = v;
          } else if (k == 'http-referrer' && v.isNotEmpty) {
            pendingHeaders['Referer'] = v;
          } else if (k == 'http-origin' && v.isNotEmpty) {
            pendingHeaders['Origin'] = v;
          }
        }
        continue;
      }

      if (line.startsWith('#KODIPROP:')) {
        final prop = line.substring('#KODIPROP:'.length).trim();
        final eqIdx = prop.indexOf('=');
        if (eqIdx > 0) {
          final k = prop.substring(0, eqIdx).trim();
          final v = prop.substring(eqIdx + 1).trim();
          if (k.endsWith('stream_headers') && v.isNotEmpty) {
            _parsePipeHeaders(v, pendingHeaders);
          }
        }
        continue;
      }

      if (line.startsWith('#')) {
        continue;
      }

      // 媒体 URL 行（支持 IPTV 常见的 URL|Referer=...&User-Agent=... 写法）
      var rawUrl = line;
      final pipeIdx = rawUrl.indexOf('|');
      if (pipeIdx > 0) {
        final headerSpec = rawUrl.substring(pipeIdx + 1).trim();
        rawUrl = rawUrl.substring(0, pipeIdx).trim();
        _parsePipeHeaders(headerSpec, pendingHeaders);
      }

      final resolvedUrl = UrlTemplate.resolveUrl(rawUrl, baseUrl: baseUrl);
      if (resolvedUrl.isEmpty) continue;

      final title = (pendingTitle != null && pendingTitle.isNotEmpty)
          ? pendingTitle
          : '频道 ${channels.length + 1}';
      final group = pendingGroup.isNotEmpty ? pendingGroup : '默认分组';
      if (groupSet.add(group)) {
        groups.add(group);
      }

      final resolvedLogo = pendingLogo != null
          ? UrlTemplate.resolveUrl(pendingLogo, baseUrl: baseUrl)
          : null;

      channels.add(
        M3uChannel(
          id: 'ch_${channels.length}_${resolvedUrl.hashCode.abs()}',
          title: title,
          url: resolvedUrl,
          group: group,
          logo: resolvedLogo,
          tvgId: pendingTvgId,
          tvgName: pendingTvgName,
          headers: Map<String, String>.unmodifiable(
            Map<String, String>.from(pendingHeaders),
          ),
        ),
      );

      // 重置当前频道暂存元数据
      pendingTitle = null;
      pendingGroup = '默认分组';
      pendingLogo = null;
      pendingTvgId = null;
      pendingTvgName = null;
      pendingHeaders.clear();
      hasPendingMeta = false;
    }

    if (channels.isEmpty && !hasPendingMeta && !looksLikeM3u(content)) {
      throw const YspException(
        YspErrorCode.schemaInvalid,
        '未在 M3U 内容中解析到任何有效频道流',
      );
    }

    return M3uPlaylist(
      title: playlistTitle,
      channels: channels,
      groups: groups,
      epgUrl: epgUrl,
    );
  }

  static Map<String, String> _parseAttributes(String text) {
    final result = <String, String>{};
    for (final match in _attrPattern.allMatches(text)) {
      final key = (match.group(1) ?? '').trim().toLowerCase();
      final value = (match.group(2) ?? '').trim();
      if (key.isNotEmpty) {
        result[key] = value;
      }
    }
    return result;
  }

  static int _findTitleSeparatorIndex(String extinfBody) {
    var inQuotes = false;
    for (var i = 0; i < extinfBody.length; i++) {
      final ch = extinfBody[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        return i;
      }
    }
    return -1;
  }

  static void _parsePipeHeaders(String spec, Map<String, String> target) {
    for (final part in spec.split('&')) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final rawKey = part.substring(0, idx).trim();
      final rawVal = part.substring(idx + 1).trim();
      if (rawKey.isEmpty || rawVal.isEmpty) continue;
      final decodedVal = _safeUrlDecode(rawVal);
      final normalizedKey = switch (rawKey.toLowerCase()) {
        'user-agent' => 'User-Agent',
        'referer' || 'referrer' => 'Referer',
        'origin' => 'Origin',
        'cookie' => 'Cookie',
        _ => rawKey,
      };
      target[normalizedKey] = decodedVal;
    }
  }

  static String _safeUrlDecode(String raw) {
    try {
      return Uri.decodeComponent(raw);
    } on ArgumentError {
      return raw;
    }
  }

  static String? _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      if (c != null && c.trim().isNotEmpty) return c.trim();
    }
    return null;
  }
}
