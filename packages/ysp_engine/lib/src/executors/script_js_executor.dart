import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto_pkg;
import 'package:dio/dio.dart';
import 'package:pointycastle/export.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../contracts/js_runtime_bridge.dart';
import '../contracts/source_execution_service.dart';
import '../utils/legacy_v1_adapter.dart';
import '../utils/url_template.dart';
import 'source_executor.dart';

class _PooledJsRuntime {
  _PooledJsRuntime({
    required this.bridge,
    required this.scriptDigest,
    required this.isLegacy,
  });

  final JsRuntimeBridge bridge;
  final String scriptDigest;
  final bool isLegacy;
  bool disposed = false;

  Future<void> _serialTail = Future<void>.value();

  /// 保证同一源实例内的脚本调用按顺序排入事件队列，防止状态交叉竞争。
  Future<T> runExclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serialTail = _serialTail.then((_) async {
      try {
        final res = await action();
        completer.complete(res);
      } on Object catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }
}

/// JavaScript 沙盒脚本执行器（同时驱动 YSP-v2 JS 与 Legacy v1 兼容垫片）。
class ScriptJsExecutor extends SourceExecutor {
  ScriptJsExecutor(
    this._context, {
    JsRuntimeBridge Function()? jsBridgeFactory,
  }) : _jsBridgeFactory = jsBridgeFactory ?? (() => NoopJsRuntimeBridge());

  final SourceExecutionContext _context;
  final JsRuntimeBridge Function() _jsBridgeFactory;
  final Map<String, _PooledJsRuntime> _pool = {};
  final Map<String, String> _remoteScriptCache = {};

  /// 将并发竞速逻辑暴露为静态纯方法，方便隔离测试与宿主复用。
  ///
  /// 使用 `Completer` 与原子标志 `settled` 确保首个成功响应即刻返回，
  /// 仅在全部候选 URL 都失败时才触发兜底回退，彻底修复旧版 `httpQuick` 竞态缺陷。
  static Future<String> raceFastestUrl({
    required List<String> urls,
    required Future<bool> Function(String url, CancelToken cancelToken) probe,
  }) {
    final cleaned = urls.map((u) => u.trim()).where((u) => u.isNotEmpty).toList();
    if (cleaned.isEmpty) return Future.value('');
    if (cleaned.length == 1) {
      final token = CancelToken();
      return probe(cleaned.first, token)
          .then((_) => cleaned.first)
          .catchError((_) => cleaned.first);
    }

    final completer = Completer<String>();
    final tokens = <CancelToken>[];
    var settled = false;
    var remaining = cleaned.length;

    void finish(String winner) {
      if (settled) return;
      settled = true;
      for (final t in tokens) {
        if (!t.isCancelled) {
          t.cancel('竞速已完成，取消慢速候选请求');
        }
      }
      if (!completer.isCompleted) {
        completer.complete(winner);
      }
    }

    for (final url in cleaned) {
      final token = CancelToken();
      tokens.add(token);
      unawaited(
        probe(url, token).then((ok) {
          if (ok && !settled) {
            finish(url);
            return;
          }
          remaining--;
          if (remaining <= 0 && !settled) {
            finish(cleaned.first);
          }
        }).catchError((Object _) {
          remaining--;
          if (remaining <= 0 && !settled) {
            finish(cleaned.first);
          }
        }),
      );
    }

    return completer.future;
  }

  @override
  Future<List<CategoryTab>> loadHomeTabs(SourceManifest source) async {
    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final raw = await _callJs(source, instance.bridge, 'getCommonList', [
          jsonEncode(const {'type': 'homeTabs', 'id': ''}),
          1,
          30,
        ]);
        final trimmed = raw.trim();
        // 若旧版 getCommonList 返回板块列表或 SYSTEM_DEF_PAGE，则智能抽取 Tab
        if (trimmed.startsWith('[')) {
          final parsed = jsonDecode(trimmed);
          if (parsed is List && parsed.isNotEmpty && parsed.first is Map) {
            final firstMap = JsonHelpers.asMap(parsed.first);
            if (firstMap.containsKey('tabInfo') ||
                (firstMap.containsKey('id') && firstMap.containsKey('title'))) {
              return LegacyV1JsAdapter.convertLegacyTabs(parsed, source);
            }
          }
        }
        return const [
          CategoryTab(
            id: 'home',
            title: '推荐',
            target: PageTarget(type: 'home', id: ''),
          ),
        ];
      }

      final raw = await _callJs(
        source,
        instance.bridge,
        'getHomeTabs',
        const [],
      );
      final decoded = _decodeJson(source, raw, 'getHomeTabs');
      if (decoded is! List) return const [];
      final tabs = <CategoryTab>[];
      for (final item in decoded) {
        if (item is Map) {
          tabs.add(CategoryTab.fromJson(JsonHelpers.asMap(item)));
        }
      }
      return tabs;
    });
  }

  @override
  Future<ContentPage> loadSectionPage(
    SourceManifest source,
    PageTarget target, {
    int page = 1,
    int pageSize = 30,
    Map<String, String> filters = const {},
  }) async {
    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final legacyParams = target.extra['params'] != null
            ? target.extra['params'].toString()
            : jsonEncode({
                'type': target.type,
                'id': target.id,
                if (target.title != null) 'title': target.title,
                if (filters.isNotEmpty) 'filters': filters,
              });
        final raw = await _callJs(source, instance.bridge, 'getCommonList', [
          legacyParams,
          page,
          pageSize,
        ]);
        return LegacyV1JsAdapter.convertLegacyCommonList(
          raw,
          source,
          currentPage: page,
          pageSize: pageSize,
        );
      }

      final raw = await _callJs(source, instance.bridge, 'getSectionPage', [
        jsonEncode(target.toJson()),
        page,
        pageSize,
        jsonEncode(filters),
      ]);
      final decoded = _decodeJson(source, raw, 'getSectionPage');
      if (decoded is Map) {
        return ContentPage.fromJson(
          JsonHelpers.asMap(decoded),
          fallbackSourceId: source.id,
        );
      }
      if (decoded is List) {
        final items = decoded
            .whereType<Map>()
            .map(
              (m) => MediaItem.fromJson(
                JsonHelpers.asMap(m),
                fallbackSourceId: source.id,
              ),
            )
            .toList();
        return ContentPage(
          sections: [
            ContentSection(
              id: target.id.isEmpty ? 'default' : target.id,
              title: target.title,
              items: items,
            ),
          ],
          hasMore: items.length >= pageSize,
          nextPage: items.length >= pageSize ? page + 1 : null,
        );
      }
      return const ContentPage();
    });
  }

  @override
  Future<ContentPage> search(
    SourceManifest source,
    String keyword, {
    int page = 1,
    Map<String, String> filters = const {},
  }) async {
    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final searchParams = jsonEncode({
          'type': 'search',
          'id': keyword,
          'keyword': keyword,
          if (filters.isNotEmpty) 'filters': filters,
        });
        final raw = await _callJs(source, instance.bridge, 'getCommonList', [
          searchParams,
          page,
          30,
        ]);
        return LegacyV1JsAdapter.convertLegacyCommonList(
          raw,
          source,
          currentPage: page,
          pageSize: 30,
        );
      }

      final raw = await _callJs(source, instance.bridge, 'search', [
        keyword,
        page,
        jsonEncode(filters),
      ]);
      final decoded = _decodeJson(source, raw, 'search');
      if (decoded is Map) {
        return ContentPage.fromJson(
          JsonHelpers.asMap(decoded),
          fallbackSourceId: source.id,
        );
      }
      return const ContentPage();
    });
  }

  @override
  Future<VideoDetail> loadVideoDetail(
    SourceManifest source,
    PageTarget target,
  ) async {
    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final tagPayload = jsonEncode({
          'id': target.id,
          'type': target.type,
          if (target.title != null) 'title': target.title,
        });
        final raw = await _callJs(
          source,
          instance.bridge,
          'getVideoDetail',
          [tagPayload],
        );
        return LegacyV1JsAdapter.convertLegacyVideoDetail(
          raw,
          source,
          fallbackId: target.id,
        );
      }

      final raw = await _callJs(source, instance.bridge, 'getVideoDetail', [
        jsonEncode(target.toJson()),
      ]);
      final decoded = _decodeJson(source, raw, 'getVideoDetail');
      if (decoded is Map) {
        return VideoDetail.fromJson(
          JsonHelpers.asMap(decoded),
          fallbackSourceId: source.id,
        );
      }
      throw YspException(
        YspErrorCode.parseError,
        'JS getVideoDetail 未返回合法对象',
        sourceId: source.id,
      );
    });
  }

  @override
  Future<PlayableStream> resolvePlayStream(
    SourceManifest source, {
    required String episodeId,
    PlayableStream? existing,
  }) async {
    if (existing != null &&
        existing.url.isNotEmpty &&
        source.engineType == SourceEngineType.legacyJsV1) {
      // 旧版脚本在剧集已直接携带有效播放地址时可免再次请求 JS，避免无谓超时
      return existing;
    }

    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final raw = await _callJs(
          source,
          instance.bridge,
          'getVideoPlayUrl',
          [episodeId],
        );
        final resolved = LegacyV1JsAdapter.convertLegacyPlayUrl(raw, source);
        if (resolved.url.isEmpty && existing != null && existing.url.isNotEmpty) {
          return existing;
        }
        return resolved;
      }

      final raw = await _callJs(source, instance.bridge, 'resolvePlayStream', [
        episodeId,
        existing != null ? jsonEncode(existing.toJson()) : null,
      ]);
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        if (existing != null) return existing;
        throw YspException(
          YspErrorCode.notFound,
          'resolvePlayStream 返回空地址',
          sourceId: source.id,
        );
      }
      if (trimmed.startsWith('{')) {
        final decoded = _decodeJson(source, trimmed, 'resolvePlayStream');
        return PlayableStream.fromJson(decoded);
      }
      return PlayableStream(
        url: trimmed,
        format: UrlTemplate.inferStreamFormat(trimmed),
        headers: source.headers,
      );
    });
  }

  @override
  Future<CreatorProfile> loadCreatorProfile(
    SourceManifest source,
    String creatorId,
  ) async {
    final instance = await _obtainRuntime(source);
    return instance.runExclusive(() async {
      if (instance.isLegacy) {
        final raw = await _callJs(
          source,
          instance.bridge,
          'getUserInfo',
          [creatorId],
        );
        return LegacyV1JsAdapter.convertLegacyUserInfo(raw, source, creatorId);
      }

      final raw = await _callJs(
        source,
        instance.bridge,
        'getCreatorProfile',
        [creatorId],
      );
      final decoded = _decodeJson(source, raw, 'getCreatorProfile');
      if (decoded is Map) {
        return CreatorProfile.fromJson(JsonHelpers.asMap(decoded));
      }
      return CreatorProfile(id: creatorId, name: creatorId);
    });
  }

  /// 通过沙盒执行旧版 `getModuleConfig()` 或探测脚本元信息（供源导入嗅探使用）。
  Future<SourceManifest> inspectLegacyConfig(SourceManifest base) async {
    final instance = await _obtainRuntime(base);
    return instance.runExclusive(() async {
      final raw = await _callJs(
        base,
        instance.bridge,
        'getModuleConfig',
        const [],
      );
      return LegacyV1JsAdapter.mergeModuleConfig(base, raw);
    });
  }

  @override
  Future<void> clearSourceCache(String sourceId) async {
    _remoteScriptCache.remove(sourceId);
    final pooled = _pool.remove(sourceId);
    if (pooled != null && !pooled.disposed) {
      pooled.disposed = true;
      await pooled.bridge.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    final instances = _pool.values.toList();
    _pool.clear();
    _remoteScriptCache.clear();
    for (final inst in instances) {
      if (!inst.disposed) {
        inst.disposed = true;
        await inst.bridge.dispose();
      }
    }
  }

  Future<_PooledJsRuntime> _obtainRuntime(SourceManifest source) async {
    final rawScript = await _loadScriptCode(source);
    final isLegacy = source.engineType == SourceEngineType.legacyJsV1;
    final digest = crypto_pkg.sha256
        .convert(utf8.encode('${source.engineType.name}::$rawScript'))
        .toString();

    final existing = _pool[source.id];
    if (existing != null && !existing.disposed) {
      if (existing.scriptDigest == digest) {
        return existing;
      }
      existing.disposed = true;
      await existing.bridge.dispose();
      _pool.remove(source.id);
    }

    final bridge = _jsBridgeFactory();
    _registerHostApis(bridge, source);

    try {
      await _evalWithTimeout(
        source,
        bridge,
        _buildV2BootstrapJs(),
        stage: '初始化 YSP 宿主垫片',
      );

      if (isLegacy) {
        final kvSnapshot = await _context.readAllKv(source.id);
        await _evalWithTimeout(
          source,
          bridge,
          LegacyV1JsAdapter.buildLegacyBootstrapJs(
            userAgent: _context.defaultUserAgent,
            initialKv: kvSnapshot,
          ),
          stage: '初始化 Legacy v1 兼容垫片',
        );
        final cleaned = LegacyV1JsAdapter.cleanLegacyScript(rawScript);
        final transformed = LegacyV1JsAdapter.rewriteLegacySyncScript(cleaned);
        await _evalWithTimeout(
          source,
          bridge,
          transformed,
          stage: '加载 Legacy v1 源脚本',
        );

        if (transformed.contains('initModel')) {
          await _callJs(
            source,
            bridge,
            '__yspRunLegacyInit',
            const ['ysp_v2'],
          );
        }
      } else {
        await _evalWithTimeout(
          source,
          bridge,
          rawScript,
          stage: '加载 YSP-v2 源脚本',
        );
      }
    } on Object {
      await bridge.dispose();
      rethrow;
    }

    final pooled = _PooledJsRuntime(
      bridge: bridge,
      scriptDigest: digest,
      isLegacy: isLegacy,
    );
    _pool[source.id] = pooled;
    return pooled;
  }

  Future<String> _loadScriptCode(SourceManifest source) async {
    final inline = source.scriptCode;
    if (inline != null && inline.trim().isNotEmpty) {
      return inline;
    }
    final cached = _remoteScriptCache[source.id];
    if (cached != null) return cached;

    final scriptUrl = source.scriptUrl?.trim() ?? '';
    if (scriptUrl.isEmpty) {
      throw YspException(
        YspErrorCode.schemaInvalid,
        'JS 源缺少 scriptCode 或 scriptUrl',
        sourceId: source.id,
      );
    }

    _context.emitLog(
      source.id,
      SourceLogLevel.info,
      '下载远程源脚本: $scriptUrl',
    );
    try {
      final response = await _context.dio.get<String>(
        scriptUrl,
        options: Options(
          headers: {
            'User-Agent': _context.defaultUserAgent,
            ...source.headers,
          },
          responseType: ResponseType.plain,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw YspException(
          YspErrorCode.networkUnreachable,
          '远程脚本下载失败，状态码: $status',
          sourceId: source.id,
        );
      }
      final code = response.data ?? '';
      if (source.sha256 != null &&
          source.sha256!.trim().isNotEmpty &&
          !ManifestValidator.verifySha256Text(
            content: code,
            expectedSha256: source.sha256!,
          )) {
        throw YspException(
          YspErrorCode.checksumMismatch,
          '远程脚本 SHA-256 校验失败',
          sourceId: source.id,
        );
      }
      _remoteScriptCache[source.id] = code;
      return code;
    } on DioException catch (e) {
      throw YspException(
        YspErrorCode.networkUnreachable,
        '下载远程脚本失败: ${e.message ?? e.type.name}',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  void _registerHostApis(JsRuntimeBridge bridge, SourceManifest source) {
    bridge.registerHostHandler('ysp_http_get', (args) async {
      final url = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final headers = args.length > 1 ? _toStringMap(args[1]) : const <String, String>{};
      return _performHttp(source, method: 'GET', url: url, headers: headers);
    });

    bridge.registerHostHandler('ysp_http_post_json', (args) async {
      final url = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final rawBody = args.length > 1 ? args[1] : null;
      final body = rawBody ?? '{}';
      final headers = args.length > 2 ? _toStringMap(args[2]) : const <String, String>{};
      return _performHttp(
        source,
        method: 'POST',
        url: url,
        headers: {'Content-Type': 'application/json', ...headers},
        body: body,
      );
    });

    bridge.registerHostHandler('ysp_http_post_form', (args) async {
      final url = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final form = args.length > 1 ? _toStringMap(args[1]) : const <String, String>{};
      final headers = args.length > 2 ? _toStringMap(args[2]) : const <String, String>{};
      return _performHttp(
        source,
        method: 'POST',
        url: url,
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          ...headers,
        },
        body: form,
      );
    });

    bridge.registerHostHandler('ysp_http_race', (args) async {
      final rawUrls = args.isNotEmpty ? args[0] : const [];
      final urls = rawUrls is List
          ? rawUrls.map((e) => e.toString()).toList()
          : rawUrls.toString().split('##');
      final headers = args.length > 1 ? _toStringMap(args[1]) : const <String, String>{};

      return raceFastestUrl(
        urls: urls,
        probe: (candidateUrl, cancelToken) async {
          final resp = await _context.dio.get<List<int>>(
            candidateUrl,
            cancelToken: cancelToken,
            options: Options(
              headers: {
                'User-Agent': _context.defaultUserAgent,
                ...source.headers,
                ...headers,
              },
              receiveTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
              responseType: ResponseType.bytes,
              validateStatus: (_) => true,
            ),
          );
          final code = resp.statusCode ?? 0;
          return code >= 200 && code < 400;
        },
      );
    });

    bridge.registerHostHandler('ysp_kv_get', (args) async {
      final key = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      return (await _context.readKv(source.id, key)) ?? '';
    });

    bridge.registerHostHandler('ysp_kv_set', (args) async {
      final key = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final value = args.length > 1 ? (args[1]?.toString() ?? '') : '';
      await _context.writeKv(source.id, key, value);
      return 'ok';
    });

    bridge.registerHostHandler('ysp_crypto', (args) async {
      final op = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final data = args.length > 1 ? args[1]?.toString() ?? '' : '';
      final key = args.length > 2 ? args[2]?.toString() ?? '' : '';
      final mode = args.length > 3 ? args[3]?.toString() ?? '' : '';
      final iv = args.length > 4 ? args[4]?.toString() ?? '' : '';
      return _executeCryptoOp(op, data, key: key, mode: mode, iv: iv);
    });

    bridge.registerHostHandler('ysp_save_file', (args) async {
      final relPath = args.isNotEmpty ? args[0]?.toString() ?? 'temp.bin' : 'temp.bin';
      final rawPayload = args.length > 1 ? args[1] : '';
      final Uint8List bytes;
      if (rawPayload is List) {
        bytes = Uint8List.fromList(
          rawPayload.map((e) => int.tryParse(e.toString()) ?? 0).toList(),
        );
      } else {
        final str = rawPayload?.toString() ?? '';
        bytes = Uint8List.fromList(utf8.encode(str));
      }

      final proxy = _context.proxyServer;
      if (proxy != null && proxy.isRunning) {
        return proxy.registerLocalFile(
          'js_files/${source.id}/$relPath',
          bytes,
        );
      }
      final safeName = relPath.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final tempFile = File(
        '${Directory.systemTemp.path}/ysp_js_${source.id}_$safeName',
      );
      await tempFile.writeAsBytes(bytes, flush: true);
      return tempFile.path;
    });

    bridge.registerHostHandler('ysp_log', (args) async {
      final rawLevel =
          args.isNotEmpty ? (args[0]?.toString().toLowerCase() ?? 'info') : 'info';
      final msg = args.length > 1
          ? (args[1]?.toString() ?? '')
          : (args.isNotEmpty ? args[0]?.toString() ?? '' : '');
      final level = switch (rawLevel) {
        'debug' => SourceLogLevel.debug,
        'warn' || 'warning' => SourceLogLevel.warn,
        'error' => SourceLogLevel.error,
        _ => SourceLogLevel.info,
      };
      _context.emitLog(source.id, level, msg);
      return 'ok';
    });
  }

  Future<String> _performHttp(
    SourceManifest source, {
    required String method,
    required String url,
    required Map<String, String> headers,
    dynamic body,
  }) async {
    try {
      final resp = await _context.dio.request<String>(
        url,
        data: body,
        options: Options(
          method: method,
          headers: {
            'User-Agent': _context.defaultUserAgent,
            ...source.headers,
            ...headers,
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      final respHeaders = <String, String>{};
      resp.headers.forEach((name, values) {
        respHeaders[name] = values.join(', ');
      });
      return jsonEncode({
        'statusCode': resp.statusCode ?? -1,
        'headers': respHeaders,
        'body': resp.data ?? '',
      });
    } on Object catch (e) {
      return jsonEncode({
        'statusCode': -1,
        'headers': const <String, String>{},
        'body': '',
        'error': e.toString(),
      });
    }
  }

  String _executeCryptoOp(
    String op,
    String data, {
    String key = '',
    String mode = '',
    String iv = '',
  }) {
    switch (op.toLowerCase()) {
      case 'md5':
        return crypto_pkg.md5.convert(utf8.encode(data)).toString();
      case 'base64encode':
        return base64Encode(utf8.encode(data));
      case 'base64decode':
        try {
          return utf8.decode(
            base64Decode(base64.normalize(data.trim())),
            allowMalformed: true,
          );
        } on Object {
          return '';
        }
      case 'aesencrypt':
      case 'aesdecrypt':
        final isEncrypt = op.toLowerCase() == 'aesencrypt';
        final isEcb = mode.toUpperCase().contains('ECB');
        final keyBytes = _fitAesKeyBytes(utf8.encode(key));
        final ivBytes = _fitLength(utf8.encode(iv), 16);
        final BlockCipher baseCipher = isEcb
            ? ECBBlockCipher(AESEngine())
            : CBCBlockCipher(AESEngine());
        final CipherParameters params = isEcb
            ? KeyParameter(keyBytes)
            : ParametersWithIV<KeyParameter>(KeyParameter(keyBytes), ivBytes);
        final cipher = PaddedBlockCipherImpl(PKCS7Padding(), baseCipher);
        cipher.init(
          isEncrypt,
          PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
            params,
            null,
          ),
        );
        if (isEncrypt) {
          final out = cipher.process(Uint8List.fromList(utf8.encode(data)));
          return base64Encode(out);
        } else {
          final rawCipher = Uint8List.fromList(
            base64Decode(base64.normalize(data.trim())),
          );
          final out = cipher.process(rawCipher);
          return utf8.decode(out, allowMalformed: true);
        }
      default:
        return '';
    }
  }

  Uint8List _fitAesKeyBytes(List<int> raw) {
    if (raw.length <= 16) return _fitLength(raw, 16);
    if (raw.length <= 24) return _fitLength(raw, 24);
    return _fitLength(raw, 32);
  }

  Uint8List _fitLength(List<int> raw, int len) {
    final out = Uint8List(len);
    final copyLen = raw.length < len ? raw.length : len;
    out.setRange(0, copyLen, raw);
    return out;
  }

  Map<String, String> _toStringMap(dynamic raw) {
    if (raw == null) return const {};
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return const {};
      try {
        final decoded = jsonDecode(trimmed);
        return JsonHelpers.asStringMap(decoded);
      } on FormatException {
        return const {};
      }
    }
    return JsonHelpers.asStringMap(raw);
  }

  Future<void> _evalWithTimeout(
    SourceManifest source,
    JsRuntimeBridge bridge,
    String script, {
    required String stage,
  }) async {
    try {
      await bridge.eval(script).timeout(
        _context.jsTimeout,
        onTimeout: () {
          throw YspException(
            YspErrorCode.scriptTimeout,
            '$stage超时（超过 ${_context.jsTimeout.inSeconds} 秒）',
            sourceId: source.id,
          );
        },
      );
    } on YspException {
      rethrow;
    } on Object catch (e) {
      throw YspException(
        YspErrorCode.scriptError,
        '$stage失败: $e',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  Future<String> _callJs(
    SourceManifest source,
    JsRuntimeBridge bridge,
    String fnName,
    List<dynamic> args,
  ) async {
    try {
      return await bridge.callFunction(fnName, args).timeout(
        _context.jsTimeout,
        onTimeout: () {
          throw YspException(
            YspErrorCode.scriptTimeout,
            '调用 JS 函数 $fnName 超时（超过 ${_context.jsTimeout.inSeconds} 秒）',
            sourceId: source.id,
          );
        },
      );
    } on YspException {
      rethrow;
    } on Object catch (e) {
      throw YspException(
        YspErrorCode.scriptError,
        '执行 JS 函数 $fnName 失败: $e',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  dynamic _decodeJson(SourceManifest source, String raw, String fnName) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      return jsonDecode(trimmed);
    } on FormatException catch (e) {
      throw YspException(
        YspErrorCode.parseError,
        'JS $fnName 返回的 JSON 无法解析: ${e.message}',
        sourceId: source.id,
        cause: e,
      );
    }
  }

  String _buildV2BootstrapJs() {
    return '''
(function(global) {
  async function __callHost(name, args) {
    if (typeof global.__yspHostCall === 'function') {
      return await global.__yspHostCall(name, args);
    }
    throw new Error('当前运行时未绑定 __yspHostCall 宿主通道');
  }

  function __tryJson(text) {
    if (typeof text !== 'string') return text;
    try { return JSON.parse(text); } catch (e) { return text; }
  }

  global.ysp = {
    httpGet: async function(url, headers) {
      var raw = await __callHost('ysp_http_get', [String(url || ''), headers || {}]);
      return __tryJson(raw);
    },
    httpPostJson: async function(url, body, headers) {
      var raw = await __callHost('ysp_http_post_json', [String(url || ''), body, headers || {}]);
      return __tryJson(raw);
    },
    httpPostForm: async function(url, form, headers) {
      var raw = await __callHost('ysp_http_post_form', [String(url || ''), form || {}, headers || {}]);
      return __tryJson(raw);
    },
    httpRace: async function(urls, headers) {
      return await __callHost('ysp_http_race', [urls || [], headers || {}]);
    },
    kvGet: async function(key) {
      return await __callHost('ysp_kv_get', [String(key || '')]);
    },
    kvSet: async function(key, val) {
      return await __callHost('ysp_kv_set', [String(key || ''), String(val === undefined || val === null ? '' : val)]);
    },
    crypto: {
      md5: async function(text) {
        return await __callHost('ysp_crypto', ['md5', String(text || '')]);
      },
      base64Encode: async function(text) {
        return await __callHost('ysp_crypto', ['base64Encode', String(text || '')]);
      },
      base64Decode: async function(text) {
        return await __callHost('ysp_crypto', ['base64Decode', String(text || '')]);
      },
      aesEncrypt: async function(text, key, mode, iv) {
        return await __callHost('ysp_crypto', ['aesEncrypt', String(text || ''), String(key || ''), String(mode || 'CBC'), String(iv || '')]);
      },
      aesDecrypt: async function(text, key, mode, iv) {
        return await __callHost('ysp_crypto', ['aesDecrypt', String(text || ''), String(key || ''), String(mode || 'CBC'), String(iv || '')]);
      }
    },
    saveFile: async function(relPath, content) {
      return await __callHost('ysp_save_file', [String(relPath || ''), content]);
    },
    log: function(level, msg) {
      if (msg === undefined) {
        msg = level;
        level = 'info';
      }
      return __callHost('ysp_log', [String(level || 'info'), String(msg === undefined || msg === null ? '' : msg)]);
    }
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
''';
  }
}
