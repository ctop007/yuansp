import 'package:ysp_protocol/ysp_protocol.dart';

/// URL 模板渲染、相对地址补全与流格式推断工具。
abstract final class UrlTemplate {
  static final RegExp _templateVarPattern = RegExp(r'\{\{([a-zA-Z0-9_.-]+)\}\}');
  static final RegExp _htmlBreakPattern = RegExp(
    r'<br\s*/?>|</p>|</div>|</li>',
    caseSensitive: false,
  );
  static final RegExp _htmlTagPattern = RegExp(r'<[^>]+>');

  /// 对 URL 或请求体模板执行变量替换。
  ///
  /// 支持 `{{baseUrl}}`、`{{id}}`、`{{type}}`、`{{page}}`、`{{pageSize}}`、
  /// `{{keyword}}`、`{{rawKeyword}}`、`{{filter.xxx}}` 与 `{{extra.xxx}}`。
  static String render(
    String template, {
    String? baseUrl,
    String? id,
    String? type,
    int? page,
    int? pageSize,
    String? keyword,
    Map<String, String> filters = const {},
    Map<String, dynamic> extra = const {},
    bool encodeValues = true,
  }) {
    if (template.isEmpty) return template;
    return template.replaceAllMapped(_templateVarPattern, (match) {
      final key = match.group(1) ?? '';
      switch (key) {
        case 'baseUrl':
          final rawBase = (baseUrl ?? '').trim();
          return rawBase.endsWith('/')
              ? rawBase.substring(0, rawBase.length - 1)
              : rawBase;
        case 'id':
          final val = id ?? '';
          return encodeValues ? Uri.encodeQueryComponent(val) : val;
        case 'rawId':
          return id ?? '';
        case 'type':
          final val = type ?? '';
          return encodeValues ? Uri.encodeQueryComponent(val) : val;
        case 'page':
          return (page ?? 1).toString();
        case 'pageSize':
          return (pageSize ?? 30).toString();
        case 'keyword':
          final kw = keyword ?? '';
          return encodeValues ? Uri.encodeQueryComponent(kw) : kw;
        case 'rawKeyword':
          return keyword ?? '';
      }

      if (key.startsWith('filter.')) {
        final filterKey = key.substring('filter.'.length);
        final val = filters[filterKey] ?? '';
        return encodeValues ? Uri.encodeQueryComponent(val) : val;
      }

      if (key.startsWith('extra.')) {
        final extraKey = key.substring('extra.'.length);
        final val = extra[extraKey]?.toString() ?? '';
        return encodeValues ? Uri.encodeQueryComponent(val) : val;
      }

      if (filters.containsKey(key)) {
        final val = filters[key] ?? '';
        return encodeValues ? Uri.encodeQueryComponent(val) : val;
      }

      return '';
    });
  }

  /// 基于 [baseUrl] 将相对路径或协议相对路径补全为绝对 URL。
  static String resolveUrl(String? rawUrl, {String? baseUrl}) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('file://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }

    final base = (baseUrl ?? '').trim();
    if (base.isEmpty) return trimmed;
    try {
      final baseUri = Uri.parse(base);
      if (trimmed.startsWith('//')) {
        return '${baseUri.scheme}:$trimmed';
      }
      return baseUri.resolve(trimmed).toString();
    } on FormatException {
      return trimmed;
    }
  }

  /// 根据链接后缀或特征自动推断流封装格式。
  static StreamFormat inferStreamFormat(String url, {String? hint}) {
    final lowerHint = (hint ?? '').trim().toLowerCase();
    if (lowerHint == 'hls' || lowerHint == 'm3u8') return StreamFormat.hls;
    if (lowerHint == 'mp4') return StreamFormat.mp4;
    if (lowerHint == 'dash' || lowerHint == 'mpd') return StreamFormat.dash;
    if (lowerHint == 'flv') return StreamFormat.flv;

    final lowerUrl = url.trim().toLowerCase();
    final pathOnly = lowerUrl.split('?').first.split('#').first;
    if (pathOnly.endsWith('.m3u8') || pathOnly.endsWith('.m3u')) {
      return StreamFormat.hls;
    }
    if (pathOnly.endsWith('.mpd')) return StreamFormat.dash;
    if (pathOnly.endsWith('.flv')) return StreamFormat.flv;
    if (pathOnly.endsWith('.mp4') ||
        pathOnly.endsWith('.mkv') ||
        pathOnly.endsWith('.mov') ||
        pathOnly.endsWith('.webm')) {
      return StreamFormat.mp4;
    }
    if (lowerUrl.contains('.m3u8')) return StreamFormat.hls;
    if (lowerUrl.contains('.flv')) return StreamFormat.flv;
    return StreamFormat.auto;
  }

  /// 清理常见 HTML 标签并反转义基础实体字符。
  static String stripHtmlTags(String raw) {
    if (raw.isEmpty) return '';
    var text = raw.replaceAll(_htmlBreakPattern, '\n');
    text = text.replaceAll(_htmlTagPattern, '');
    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
    return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }
}
