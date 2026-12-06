import 'dart:convert';

import 'package:xml/xml.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

/// 通用弹幕解析器，兼容常见 JSON 列表/数组与 B 站标准 XML `<d p="...">` 格式。
abstract final class DanmakuParser {
  /// 解析远程返回的弹幕文本，按时间升序返回 [DanmakuItem] 列表。
  static List<DanmakuItem> parse(String rawContent) {
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) return const [];

    if (trimmed.startsWith('<')) {
      return _parseXml(trimmed);
    }
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return _parseJson(trimmed);
    }
    return const [];
  }

  static List<DanmakuItem> _parseXml(String xmlText) {
    final items = <DanmakuItem>[];
    try {
      final doc = XmlDocument.parse(xmlText);
      for (final node in doc.findAllElements('d')) {
        final text = node.innerText.trim();
        if (text.isEmpty) continue;
        final pAttr = node.getAttribute('p') ?? '';
        final parts = pAttr.split(',');
        final timeSec =
            parts.isNotEmpty ? (double.tryParse(parts[0].trim()) ?? 0.0) : 0.0;
        final modeCode =
            parts.length > 1 ? (int.tryParse(parts[1].trim()) ?? 1) : 1;
        final colorVal =
            parts.length > 3 ? (int.tryParse(parts[3].trim()) ?? 16777215) : 16777215;

        items.add(
          DanmakuItem(
            timeSec: timeSec,
            text: text,
            colorHex: _intColorToHex(colorVal),
            mode: _parseModeCode(modeCode),
          ),
        );
      }
    } on XmlException {
      return const [];
    }

    items.sort((a, b) => a.timeSec.compareTo(b.timeSec));
    return items;
  }

  static List<DanmakuItem> _parseJson(String jsonText) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException {
      return const [];
    }

    List<dynamic>? rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map) {
      final map = JsonHelpers.asMap(decoded);
      final candidate =
          map['danmuku'] ??
          map['danmaku'] ??
          map['data'] ??
          map['list'] ??
          map['items'];
      if (candidate is List) {
        rawList = candidate;
      }
    }

    if (rawList == null || rawList.isEmpty) return const [];

    final items = <DanmakuItem>[];
    for (final entry in rawList) {
      if (entry is Map) {
        final map = JsonHelpers.asMap(entry);
        final text = JsonHelpers.asString(
          map['text'] ?? map['content'] ?? map['msg'] ?? map['title'],
        ).trim();
        if (text.isEmpty) continue;

        final timeSec =
            JsonHelpers.asNullableDouble(
              map['timeSec'] ?? map['time'] ?? map['t'],
            ) ??
            0.0;
        final colorHex = _normalizeColor(map['colorHex'] ?? map['color']);
        final mode = _parseModeValue(map['mode'] ?? map['type']);
        items.add(
          DanmakuItem(
            timeSec: timeSec,
            text: text,
            colorHex: colorHex,
            mode: mode,
          ),
        );
      } else if (entry is List && entry.length >= 5) {
        // 兼容常见紧凑数组结构：[timeSec, mode, colorIntOrHex, author, text]
        final timeSec = JsonHelpers.asNullableDouble(entry[0]) ?? 0.0;
        final mode = _parseModeValue(entry[1]);
        final colorHex = _normalizeColor(entry[2]);
        final text = JsonHelpers.asString(entry[4]).trim();
        if (text.isEmpty) continue;
        items.add(
          DanmakuItem(
            timeSec: timeSec,
            text: text,
            colorHex: colorHex,
            mode: mode,
          ),
        );
      }
    }

    items.sort((a, b) => a.timeSec.compareTo(b.timeSec));
    return items;
  }

  static DanmakuMode _parseModeCode(int code) {
    return switch (code) {
      4 => DanmakuMode.bottom,
      5 => DanmakuMode.top,
      _ => DanmakuMode.scroll,
    };
  }

  static DanmakuMode _parseModeValue(Object? raw) {
    if (raw is int) return _parseModeCode(raw);
    if (raw is num) return _parseModeCode(raw.toInt());
    final text = JsonHelpers.asString(raw).trim().toLowerCase();
    final asInt = int.tryParse(text);
    if (asInt != null) return _parseModeCode(asInt);
    return switch (text) {
      'top' => DanmakuMode.top,
      'bottom' => DanmakuMode.bottom,
      _ => DanmakuMode.scroll,
    };
  }

  static String _normalizeColor(Object? raw) {
    if (raw == null) return '#FFFFFF';
    if (raw is int) return _intColorToHex(raw);
    if (raw is num) return _intColorToHex(raw.toInt());
    final text = raw.toString().trim();
    if (text.isEmpty) return '#FFFFFF';
    if (text.startsWith('#')) {
      final hex = text.substring(1).toUpperCase();
      if (hex.length == 6 || hex.length == 8) return '#$hex';
      return '#FFFFFF';
    }
    final asInt = int.tryParse(text);
    if (asInt != null) return _intColorToHex(asInt);
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(text)) {
      return '#${text.toUpperCase()}';
    }
    return '#FFFFFF';
  }

  static String _intColorToHex(int colorInt) {
    final rgb = colorInt & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
