import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

/// 测试用可控 JS 桥接桩，用于验证实例池化复用、超时保护、宿主能力注入及 Legacy 适配。
class MockJsRuntimeBridge implements JsRuntimeBridge {
  MockJsRuntimeBridge({
    this.delay = Duration.zero,
    this.onCall,
  });

  final Duration delay;
  final Future<String> Function(
    String name,
    List<dynamic> args,
    Map<String, Future<String> Function(List<dynamic>)> hostHandlers,
  )? onCall;

  final List<String> evaluatedScripts = [];
  final Map<String, Future<String> Function(List<dynamic>)> hostHandlers = {};
  int evalCount = 0;
  int callCount = 0;
  bool disposed = false;

  @override
  Future<void> eval(String script) async {
    evalCount++;
    evaluatedScripts.add(script);
  }

  @override
  Future<String> callFunction(String name, List<dynamic> args) async {
    callCount++;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (onCall != null) {
      return onCall!(name, args, hostHandlers);
    }
    return '{}';
  }

  @override
  void registerHostHandler(
    String name,
    Future<String> Function(List<dynamic> args) handler,
  ) {
    hostHandlers[name] = handler;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

void main() {
  group('Catalog / M3U / CmsV10 / Rule / JS / 统一源执行服务测试', () {
    late HttpServer mockServer;
    late String baseUrl;
    late Directory proxyDir;
    late LocalMediaProxyServerImpl proxyServer;

    setUp(() async {
      mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${mockServer.port}';
      proxyDir = await Directory.systemTemp.createTemp('ysp_engine_proxy_');
      proxyServer = LocalMediaProxyServerImpl(rootDir: proxyDir);
      await proxyServer.start();
    });

    tearDown(() async {
      await proxyServer.dispose();
      if (await proxyDir.exists()) {
        await proxyDir.delete(recursive: true);
      }
      await mockServer.close(force: true);
    });

    test('CatalogSourceExecutor 支持远程 M3U 解析、分组筛选、搜索及代理自动打包', () async {
      mockServer.listen((req) async {
        if (req.uri.path == '/iptv.m3u') {
          req.response.write('''
#EXTM3U x-tvg-url="https://epg.example/guide.xml"
#EXTINF:-1 tvg-logo="$baseUrl/logo1.png" group-title="新闻",开源新闻频道
#EXTVLCOPT:http-referrer=https://tv.example/
https://stream.example/news/live.m3u8
#EXTINF:-1 group-title="纪录片",自然纪录片
https://stream.example/doc/play.mp4|Referer=https://doc.example/&User-Agent=TestPlayer
''');
        }
        await req.response.close();
      });

      final service = SourceExecutionServiceImpl(proxyServer: proxyServer);
      addTearDown(service.dispose);

      final source = SourceManifest(
        id: 'test.m3u',
        name: '公开直播测试',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {'m3uUrl': '$baseUrl/iptv.m3u'},
      );

      final tabs = await service.loadHomeTabs(source);
      expect(tabs.map((t) => t.title), containsAll(['全部频道', '新闻', '纪录片']));

      final newsPage = await service.loadSectionPage(
        source,
        const PageTarget(type: 'category', id: '新闻'),
      );
      expect(newsPage.allItems, hasLength(1));
      expect(newsPage.allItems.first.title, equals('开源新闻频道'));
      // 因附带 Referer 请求头，流地址应自动经过本地媒体代理打包
      expect(
        newsPage.allItems.first.playStream?.url,
        startsWith('${proxyServer.baseUrl}/proxy?token='),
      );
      expect(
        newsPage.allItems.first.playStream?.headers['Referer'],
        equals('https://tv.example/'),
      );

      final searchRes = await service.search(source, '纪录');
      expect(searchRes.allItems, hasLength(1));
      expect(searchRes.allItems.first.title, equals('自然纪录片'));

      final detail = await service.loadVideoDetail(
        source,
        PageTarget(type: 'detail', id: searchRes.allItems.first.id),
      );
      expect(detail.routes.first.episodes, hasLength(1));
    });

    test('CmsV10SourceExecutor 完整兼容苹果 CMS v10 JSON 与 XML 接口', () async {
      mockServer.listen((req) async {
        final ac = req.uri.queryParameters['ac'];
        final wd = req.uri.queryParameters['wd'];
        final ids = req.uri.queryParameters['ids'];

        if (req.uri.path == '/api_json') {
          if (ac == 'list') {
            req.response.write(
              jsonEncode({
                'code': 1,
                'page': 1,
                'pagecount': 1,
                'class': [
                  {'type_id': 1, 'type_name': '开源电影'},
                  {'type_id': 2, 'type_name': '动画短片'},
                ],
              }),
            );
          } else if (ids == '101') {
            req.response.write(
              jsonEncode({
                'code': 1,
                'list': [
                  {
                    'vod_id': 101,
                    'vod_name': '大象之梦',
                    'vod_pic': '$baseUrl/poster.jpg',
                    'vod_remarks': '1080P',
                    'vod_score': '9.1',
                    'vod_year': '2006',
                    'vod_area': '荷兰',
                    'vod_actor': '角色A,角色B',
                    'vod_director': '导演X',
                    'vod_content': '<p>第一部开源电影</p>',
                    'vod_play_from': r'HLS主线$$$MP4备线',
                    'vod_play_url':
                        r'第01集$https://cdn.example/e1.m3u8#第02集$https://cdn.example/e2.m3u8$$$正片$https://cdn.example/full.mp4',
                  },
                ],
              }),
            );
          } else {
            req.response.write(
              jsonEncode({
                'code': 1,
                'page': 1,
                'pagecount': 2,
                'limit': 20,
                'list': [
                  {
                    'vod_id': 101,
                    'vod_name': wd != null ? '搜索命中:$wd' : '大象之梦',
                    'vod_pic': '$baseUrl/poster.jpg',
                    'vod_remarks': '4K',
                    'vod_score': '9.1',
                  },
                ],
              }),
            );
          }
        } else if (req.uri.path == '/api_xml') {
          req.response.write('''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="5.1">
  <list page="1" pagecount="1" pagesize="20" recordcount="1">
    <video>
      <last>2026-12-06</last>
      <id>202</id>
      <tid>3</tid>
      <name><![CDATA[Sintel 开源短片]]></name>
      <type>动画</type>
      <pic>$baseUrl/sintel.jpg</pic>
      <note>完结</note>
      <dl>
        <dd flag="直链源"><![CDATA[全集\$https://cdn.example/sintel.m3u8]]></dd>
      </dl>
    </video>
  </list>
  <class>
    <ty id="3">动画</ty>
  </class>
</rss>
''');
        }
        await req.response.close();
      });

      final service = SourceExecutionServiceImpl();
      addTearDown(service.dispose);

      final jsonCms = SourceManifest(
        id: 'cms.json',
        name: 'CMS JSON源',
        version: '1.0.0',
        engineType: SourceEngineType.cms,
        config: {'apiBase': '$baseUrl/api_json'},
      );

      final tabs = await service.loadHomeTabs(jsonCms);
      expect(tabs.length, equals(3));
      expect(tabs[1].title, equals('开源电影'));

      final page1 = await service.loadSectionPage(
        jsonCms,
        tabs[1].target,
        page: 1,
      );
      expect(page1.hasMore, isTrue);
      expect(page1.nextPage, equals(2));
      expect(page1.allItems.first.title, equals('大象之梦'));

      final detail = await service.loadVideoDetail(
        jsonCms,
        const PageTarget(type: 'detail', id: '101'),
      );
      expect(detail.summary, equals('第一部开源电影'));
      expect(detail.routes, hasLength(2));
      expect(detail.routes[0].name, equals('HLS主线'));
      expect(detail.routes[0].episodes, hasLength(2));
      expect(detail.routes[1].episodes.first.stream?.format, StreamFormat.mp4);

      final resolved = await service.resolvePlayStream(
        jsonCms,
        episodeId: detail.routes[0].episodes[1].id,
      );
      expect(resolved.url, equals('https://cdn.example/e2.m3u8'));

      // 测试 XML CMS 兼容性
      final xmlCms = SourceManifest(
        id: 'cms.xml',
        name: 'CMS XML源',
        version: '1.0.0',
        engineType: SourceEngineType.cms,
        config: {'apiBase': '$baseUrl/api_xml'},
      );
      final xmlTabs = await service.loadHomeTabs(xmlCms);
      expect(xmlTabs.last.title, equals('动画'));
      final xmlDetail = await service.loadVideoDetail(
        xmlCms,
        const PageTarget(type: 'detail', id: '202'),
      );
      expect(xmlDetail.title, equals('Sintel 开源短片'));
      expect(
        xmlDetail.routes.first.episodes.first.stream?.url,
        equals('https://cdn.example/sintel.m3u8'),
      );
    });

    test('DeclarativeRuleExecutor 支持模板替换、AES响应解密、JSONPath、HTML与Regex提取', () async {
      const decryptSpec = MediaDecryptSpec(
        algorithm: MediaDecryptAlgorithm.aesCbc,
        key: '1234567890abcdef',
        iv: 'abcdef1234567890',
        headerMagicCheck: false,
      );

      mockServer.listen((req) async {
        if (req.uri.path == '/rule/list') {
          final year = req.uri.queryParameters['year'];
          final pg = req.uri.queryParameters['pg'];
          final payload = jsonEncode({
            'data': {
              'hasMore': false,
              'items': [
                {
                  'id': 'v_${year}_$pg',
                  'title': '加密列表影片($year-$pg)',
                  'pic': '/img/cover.jpg',
                },
              ],
            },
          });
          final cipher = MediaDecryptor.encryptBytes(
            Uint8List.fromList(utf8.encode(payload)),
            decryptSpec,
          );
          req.response.add(cipher);
        } else if (req.uri.path == '/rule/detail/v_2026_1') {
          req.response.write('''
<html>
  <body>
    <h1>规则详情标题</h1>
    <div class="poster"><img data-src="/covers/hero.png" /></div>
    <p class="desc">这是 HTML 解析出的剧情简介</p>
    <div class="route">
      <span class="rname">高速线路</span>
      <a class="ep" href="/play/ep_88">第1集</a>
    </div>
  </body>
</html>
''');
        } else if (req.uri.path == '/play/ep_88') {
          req.response.write(
            '<script>var config = { url: "https://media.example/master.m3u8" };</script>',
          );
        }
        await req.response.close();
      });

      final service = SourceExecutionServiceImpl(proxyServer: proxyServer);
      addTearDown(service.dispose);

      final ruleSource = SourceManifest(
        id: 'rule.demo',
        name: '规则引擎测试源',
        version: '1.0.0',
        engineType: SourceEngineType.rule,
        config: {
          'baseUrl': baseUrl,
          'home': {
            'request': {
              'url': '{{baseUrl}}/rule/list?year={{filter.year}}&pg={{page}}',
              'decrypt': decryptSpec.toJson(),
            },
            'mode': 'json_path',
            'list': r'$.data.items[*]',
            'fields': {
              'id': r'$.id',
              'title': r'$.title',
              'cover': r'$.pic',
            },
            'hasMore': r'$.data.hasMore',
          },
          'detail': {
            'request': {'url': '{{baseUrl}}/rule/detail/{{id}}'},
            'mode': 'html',
            'fields': {
              'title': 'h1@text',
              'cover': '.poster img@data-src||.poster img@src',
              'summary': '.desc@text',
            },
            'routes': {
              'list': '.route',
              'name': '.rname@text',
              'episodes': {
                'list': 'a.ep',
                'id': r'@href##/play/([^/]+)##1',
                'title': '@text',
              },
            },
          },
          'play': {
            'request': {'url': '{{baseUrl}}/play/{{id}}'},
            'mode': 'regex',
            'fields': {
              'url': r'''url:\s*["'](https?://[^"']+)["']''',
              'quality': 'const:1080P',
            },
            'headers': {'Referer': '{{baseUrl}}/'},
          },
        },
      );

      final page = await service.loadSectionPage(
        ruleSource,
        const PageTarget(type: 'home', id: 'home'),
        page: 1,
        filters: const {'year': '2026'},
      );
      expect(page.allItems, hasLength(1));
      expect(page.allItems.first.title, equals('加密列表影片(2026-1)'));
      expect(page.allItems.first.cover?.url, equals('$baseUrl/img/cover.jpg'));

      final detail = await service.loadVideoDetail(
        ruleSource,
        PageTarget(type: 'detail', id: page.allItems.first.id),
      );
      expect(detail.title, equals('规则详情标题'));
      expect(detail.cover?.url, equals('$baseUrl/covers/hero.png'));
      expect(detail.summary, equals('这是 HTML 解析出的剧情简介'));
      expect(detail.routes.first.episodes.first.id, equals('ep_88'));

      final stream = await service.resolvePlayStream(
        ruleSource,
        episodeId: detail.routes.first.episodes.first.id,
      );
      expect(stream.quality, equals('1080P'));
      expect(stream.headers['Referer'], equals('$baseUrl/'));
      expect(stream.url, startsWith('${proxyServer.baseUrl}/proxy?token='));
    });

    test('ScriptJsExecutor 池化复用、超时保护、KV隔离与 ysp.httpRace 竞态修复', () async {
      var bridgeCreateCount = 0;
      late MockJsRuntimeBridge activeBridge;

      final service = SourceExecutionServiceImpl(
        jsTimeout: const Duration(milliseconds: 120),
        jsBridgeFactory: () {
          bridgeCreateCount++;
          activeBridge = MockJsRuntimeBridge(
            onCall: (name, args, hostHandlers) async {
              if (name == 'getHomeTabs') {
                // 写入并读取源隔离 KV 验证
                await hostHandlers['ysp_kv_set']!(['token', 'abc123']);
                final readBack = await hostHandlers['ysp_kv_get']!(['token']);
                return jsonEncode([
                  {'id': readBack, 'title': 'Tab-$readBack'},
                ]);
              }
              if (name == 'search') {
                return jsonEncode({
                  'sections': [
                    {
                      'id': 's1',
                      'items': [
                        {'id': 'js_1', 'title': 'JS命中:${args[0]}'},
                      ],
                    },
                  ],
                });
              }
              if (name == 'getVideoDetail') {
                await Future<void>.delayed(const Duration(milliseconds: 250));
                return '{}';
              }
              return '{}';
            },
          );
          return activeBridge;
        },
      );
      addTearDown(service.dispose);

      const jsSource = SourceManifest(
        id: 'js.pooled',
        name: 'JS池化测试源',
        version: '2.0.0',
        engineType: SourceEngineType.js,
        scriptCode: 'function getHomeTabs() {}',
      );

      // 连续两次调用只应初始化 1 个池化桥接实例
      final tabs = await service.loadHomeTabs(jsSource);
      expect(tabs.first.id, equals('abc123'));
      final searchRes = await service.search(jsSource, '科幻');
      expect(searchRes.allItems.first.title, equals('JS命中:科幻'));
      expect(bridgeCreateCount, equals(1));

      // 超时熔断抛出 scriptTimeout
      await expectLater(
        () => service.loadVideoDetail(
          jsSource,
          const PageTarget(type: 'detail', id: 'timeout_id'),
        ),
        throwsA(
          isA<YspException>().having(
            (e) => e.code,
            'code',
            YspErrorCode.scriptTimeout,
          ),
        ),
      );

      // 验证 ysp.httpRace 竞态修复：1号立刻失败，2号慢速，3号快速成功 => 应胜出 3 号，且只触发 1 次返回
      final winner = await ScriptJsExecutor.raceFastestUrl(
        urls: const ['https://fail.example', 'https://slow.example', 'https://fast.example'],
        probe: (url, _) async {
          if (url.contains('fail')) {
            throw const SocketException('立刻失败');
          }
          if (url.contains('slow')) {
            await Future<void>.delayed(const Duration(milliseconds: 120));
            return true;
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return true;
        },
      );
      expect(winner, equals('https://fast.example'));

      // 全部失败时回退首个候选地址
      final fallbackWinner = await ScriptJsExecutor.raceFastestUrl(
        urls: const ['https://a.example', 'https://b.example'],
        probe: (_, _) async => false,
      );
      expect(fallbackWinner, equals('https://a.example'));
    });

    test('LegacyV1JsAdapter 兼容转换、?headers=/?encrypt=1 剥离与同步脚本 async 改写', () async {
      // 1. 测试同步 JS 自动 async/await 改写器
      const legacyCode = '''
//CLEAT_START_TAG
secret_block();
//CLEAT_END_TAG
function fetchHelper(u) {
  var note = "httpGet('fake')"; // 注释和字符串内不应被改写
  return httpGet(u, "{}");
}
function getCommonList(params, page, limit) {
  var raw = fetchHelper("https://api.example/list?p=" + page);
  return raw;
}
''';
      final cleaned = LegacyV1JsAdapter.cleanLegacyScript(legacyCode);
      expect(cleaned, isNot(contains('secret_block')));

      final rewritten = LegacyV1JsAdapter.rewriteLegacySyncScript(cleaned);
      expect(rewritten, contains('async function fetchHelper'));
      expect(rewritten, contains('async function getCommonList'));
      expect(rewritten, contains('(await httpGet(u, "{}"))'));
      expect(rewritten, contains('(await fetchHelper("https://api.example/list?p=" + page))'));
      expect(rewritten, contains('"httpGet(\'fake\')"'));

      // 2. 测试 ?headers= 与 ?encrypt=1 识别及旧版 JSON 转 YSP-v2 模型
      final encodedHeaders = base64Encode(
        utf8.encode(
          jsonEncode({
            'Referer': Uri.encodeComponent('https://legacy.origin/'),
            'X-Custom': 'v1',
          }),
        ),
      );
      final rawLegacyCommonList = jsonEncode([
        {
          'tabInfo': {'id': 'hot', 'title': '热门推荐', 'type': 'category'},
          'cacheDuration': 5,
          'config': {'spanCount': 2, 'isFlowLayout': true},
          'list': [
            {
              'videoId': 'leg_001',
              'title': '旧版兼容影片',
              'info': '高清',
              'cover': 'https://img.example/1.jpg?w=300&headers=$encodedHeaders?encrypt=1',
              'playUrl': 'https://cdn.example/v1.mp4?headers=$encodedHeaders&encrypt=1',
              'hasDownload': true,
            },
          ],
        },
      ]);

      const legacySource = SourceManifest(
        id: 'legacy.test',
        name: '旧版兼容源',
        version: '1.0.0',
        engineType: SourceEngineType.legacyJsV1,
        scriptCode: 'function getCommonList(){}',
        config: {
          'imageDecrypt': {'algorithm': 'xor', 'key': 'legkey'},
        },
      );

      final page = LegacyV1JsAdapter.convertLegacyCommonList(
        rawLegacyCommonList,
        legacySource,
      );
      expect(page.sections, hasLength(1));
      expect(page.sections.first.layoutHint, equals(LayoutHint.waterfall));
      expect(page.sections.first.cacheTtlSec, equals(300));
      final item = page.allItems.first;
      expect(item.cover?.url, equals('https://img.example/1.jpg?w=300'));
      expect(item.cover?.headers['Referer'], equals('https://legacy.origin/'));
      expect(item.cover?.decrypt?.algorithm, equals(MediaDecryptAlgorithm.xor));
      expect(item.playStream?.url, equals('https://cdn.example/v1.mp4'));
      expect(item.playStream?.headers['X-Custom'], equals('v1'));
      expect(item.playStream?.decrypt?.key, equals('legkey'));

      // 3. SYSTEM_DEF_PAGE 转 searchOnlyHint
      final searchHintPage = LegacyV1JsAdapter.convertLegacyCommonList(
        jsonEncode({'type': 'SYSTEM_DEF_PAGE', 'page': 'default_search_page'}),
        legacySource,
      );
      expect(searchHintPage.searchOnlyHint, isTrue);
    });

    test('aggregateSearch 并发流式搜索且单源失败隔离 + 弹幕解析 + 源嗅探校验 + 实时日志', () async {
      final logs = <SourceLogEntry>[];
      final service = SourceExecutionServiceImpl(
        jsBridgeFactory: () => MockJsRuntimeBridge(
          onCall: (name, args, _) async {
            throw StateError('模拟脚本运行时崩溃');
          },
        ),
      );
      final logSub = service.logsStream.listen(logs.add);
      addTearDown(() async {
        await logSub.cancel();
        await service.dispose();
      });

      final goodSource = const SourceManifest(
        id: 'good.cat',
        name: '正常片单源',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {
          'items': [
            {'id': 'g1', 'title': '开源太空电影'},
          ],
        },
      );
      const badSource = SourceManifest(
        id: 'bad.js',
        name: '异常脚本源',
        version: '1.0.0',
        engineType: SourceEngineType.js,
        scriptCode: 'function search(){}',
      );

      final results = await service
          .aggregateSearch([goodSource, badSource], '太空')
          .toList();
      expect(results, hasLength(2));

      final goodRes = results.firstWhere((r) => r.source.id == 'good.cat');
      final badRes = results.firstWhere((r) => r.source.id == 'bad.js');
      expect(goodRes.isSuccess, isTrue);
      expect(goodRes.items, hasLength(1));
      expect(badRes.isSuccess, isFalse);
      expect(badRes.error, isNotNull);

      // 验证弹幕解析（XML 与 JSON）
      mockServer.listen((req) async {
        if (req.uri.path == '/dm.xml') {
          req.response.write(
            '<i><d p="15.5,5,25,16711680,0,0,u,1">顶部红字弹幕</d><d p="3.2,1,25,16777215,0,0,u,2">普通弹幕</d></i>',
          );
        } else if (req.uri.path == '/dm.json') {
          req.response.write(
            jsonEncode([
              {'timeSec': 8.0, 'text': 'JSON弹幕', 'color': '#00FF00', 'mode': 'bottom'},
            ]),
          );
        }
        await req.response.close();
      });

      final xmlDm = await service.loadDanmaku(goodSource, '$baseUrl/dm.xml');
      expect(xmlDm, hasLength(2));
      expect(xmlDm.first.text, equals('普通弹幕'));
      expect(xmlDm.last.mode, equals(DanmakuMode.top));
      expect(xmlDm.last.colorHex, equals('#FF0000'));

      final jsonDm = await service.loadDanmaku(goodSource, '$baseUrl/dm.json');
      expect(jsonDm, hasLength(1));
      expect(jsonDm.first.mode, equals(DanmakuMode.bottom));

      // 验证输入源嗅探校验（M3U 与 Legacy JS）
      final inspectedM3u = await service.validateAndInspectSource('''
#EXTM3U
#EXTINF:-1 group-title="测试",测试频道1
https://cdn.example/test.m3u8
''');
      expect(inspectedM3u.engineType, equals(SourceEngineType.catalog));

      final inspectedLegacy = await service.validateAndInspectSource('''
function getModuleConfig() {
  return JSON.stringify({
    mid: "legacy.demo",
    moduleName: "兼容测试模块",
    version: "1.2.3",
    hasSearch: true
  });
}
function getCommonList(p, pg, l) { return "[]"; }
''');
      expect(inspectedLegacy.engineType, equals(SourceEngineType.legacyJsV1));
      expect(inspectedLegacy.id, equals('legacy.demo'));
      expect(inspectedLegacy.hasCapability(SourceCapability.search), isTrue);

      await Future<void>.delayed(Duration.zero);
      expect(logs, isNotEmpty);
    });

    test('ScriptJsExecutor 宿主能力通道（HTTP GET/POST/Crypto/SaveFile）端到端测试', () async {
      mockServer.listen((req) async {
        final body = await utf8.decoder.bind(req).join();
        req.response.write(
          jsonEncode({
            'method': req.method,
            'path': req.uri.path,
            'ct': req.headers.contentType?.mimeType ?? '',
            'body': body,
          }),
        );
        await req.response.close();
      });

      final service = SourceExecutionServiceImpl(
        proxyServer: proxyServer,
        jsBridgeFactory: () => MockJsRuntimeBridge(
          onCall: (name, args, hostHandlers) async {
            final getResp = jsonDecode(
              await hostHandlers['ysp_http_get']!(['$baseUrl/hello']),
            ) as Map<String, dynamic>;
            final postJsonResp = jsonDecode(
              await hostHandlers['ysp_http_post_json']!(
                ['$baseUrl/postj', {'k': 'v'}],
              ),
            ) as Map<String, dynamic>;
            final postFormResp = jsonDecode(
              await hostHandlers['ysp_http_post_form']!(
                ['$baseUrl/postf', {'a': '1'}],
              ),
            ) as Map<String, dynamic>;

            final md5Val = await hostHandlers['ysp_crypto']!(['md5', 'yuansp']);
            final encVal = await hostHandlers['ysp_crypto']!(
              ['aesEncrypt', 'hello_aes', '1234567890abcdef', 'CBC', 'abcdef1234567890'],
            );
            final decVal = await hostHandlers['ysp_crypto']!(
              ['aesDecrypt', encVal, '1234567890abcdef', 'CBC', 'abcdef1234567890'],
            );
            final savedUrl = await hostHandlers['ysp_save_file']!(
              ['sub/test.m3u8', '#EXTM3U'],
            );
            await hostHandlers['ysp_log']!(['info', '宿主日志测试']);

            return jsonEncode({
              'url': savedUrl,
              'quality': '$md5Val:$decVal:${getResp['statusCode']}:${postJsonResp['statusCode']}:${postFormResp['statusCode']}',
            });
          },
        ),
      );
      addTearDown(service.dispose);

      const source = SourceManifest(
        id: 'js.hostapi',
        name: '宿主接口测试',
        version: '2.0.0',
        engineType: SourceEngineType.js,
        scriptCode: 'function resolvePlayStream() {}',
      );

      final stream = await service.resolvePlayStream(
        source,
        episodeId: 'ep_host',
      );
      expect(stream.url, startsWith('${proxyServer.baseUrl}/files/js_files/'));
      expect(stream.quality, contains(':hello_aes:200:200:200'));
    });

    test('真实内置示例源（Blender 开源影院与短视频流）全链路解析测试', () async {
      final service = SourceExecutionServiceImpl(proxyServer: proxyServer);
      addTearDown(service.dispose);

      final blenderRaw = await File(
        '../../sources/demos/blender-open-movies.ysp.json',
      ).readAsString();
      final blenderSource = await service.validateAndInspectSource(blenderRaw);
      final tabs = await service.loadHomeTabs(blenderSource);
      expect(tabs.length, equals(3));

      // 首 Tab 应包含顶层轮播与精选网格
      final homePage = await service.loadSectionPage(
        blenderSource,
        tabs.first.target,
      );
      expect(homePage.sections.length, greaterThanOrEqualTo(2));

      // 加载大雄兔详情应含多线路与内联弹幕
      final detail = await service.loadVideoDetail(
        blenderSource,
        const PageTarget(type: 'detail', id: 'bbb_2008'),
      );
      expect(detail.routes.length, equals(2));
      expect(detail.danmakuUrl, equals('inline://bbb_2008'));
      final danmaku = await service.loadDanmaku(
        blenderSource,
        detail.danmakuUrl!,
      );
      expect(danmaku, isNotEmpty);

      // 加载短视频示例源的创作者资料与作品集
      final shortsRaw = await File(
        '../../sources/demos/open-shorts-feed.ysp.json',
      ).readAsString();
      final shortsSource = await service.validateAndInspectSource(shortsRaw);
      final creator = await service.loadCreatorProfile(
        shortsSource,
        'creator_peach',
      );
      expect(creator.name, equals('Peach 动画工坊'));
      final creatorWorks = await service.loadSectionPage(
        shortsSource,
        const PageTarget(type: 'creator', id: 'creator_peach'),
      );
      expect(creatorWorks.allItems, isNotEmpty);
    });
  });
}
