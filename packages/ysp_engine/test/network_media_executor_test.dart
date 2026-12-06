import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

void main() {
  group('NetworkMediaSourceExecutor 正规网络媒体协议测试', () {
    late HttpServer mockServer;
    late String baseUrl;
    late SourceExecutionServiceImpl service;

    setUp(() async {
      mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${mockServer.port}';
      service = SourceExecutionServiceImpl();

      mockServer.listen((request) async {
        final path = request.uri.path;
        final res = request.response;

        // WebDAV PROPFIND 模拟
        if (path.startsWith('/dav/') && request.method == 'PROPFIND') {
          final auth = request.headers.value('authorization') ?? '';
          if (auth != 'Basic ${base64Encode(utf8.encode('admin:pass123'))}') {
            res.statusCode = HttpStatus.unauthorized;
            await res.close();
            return;
          }
          res.statusCode = 207;
          res.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
          if (path == '/dav/movies/') {
            res.write('''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/dav/movies/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/movies/SciFi/</D:href>
    <D:propstat><D:prop><D:displayname>科幻片</D:displayname><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/movies/Travel%20Vlog.mp4</D:href>
    <D:propstat><D:prop><D:displayname>Travel Vlog.mp4</D:displayname><D:getcontentlength>10485760</D:getcontentlength><D:resourcetype/></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/movies/notes.txt</D:href>
    <D:propstat><D:prop><D:displayname>notes.txt</D:displayname><D:getcontentlength>128</D:getcontentlength><D:resourcetype/></D:prop></D:propstat>
  </D:response>
</D:multistatus>''');
          } else {
            res.write('''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/dav/movies/SciFi/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/movies/SciFi/Odyssey.mkv</D:href>
    <D:propstat><D:prop><D:displayname>Odyssey.mkv</D:displayname><D:getcontentlength>52428800</D:getcontentlength><D:resourcetype/></D:prop></D:propstat>
  </D:response>
</D:multistatus>''');
          }
          await res.close();
          return;
        }

        // Emby / Jellyfin 模拟
        if (path == '/emby/Users/AuthenticateByName' && request.method == 'POST') {
          res.statusCode = 200;
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'AccessToken': 'emby_tok_888',
            'User': {'Id': 'u_001'},
          }));
          await res.close();
          return;
        }
        if (path == '/emby/Users/u_001/Views') {
          res.statusCode = 200;
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'Items': [
              {'Id': 'lib_movie', 'Name': '电影库'},
              {'Id': 'lib_tv', 'Name': '纪录片'},
            ],
          }));
          await res.close();
          return;
        }
        if (path == '/emby/Users/u_001/Items') {
          res.statusCode = 200;
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'TotalRecordCount': 1,
            'Items': [
              {
                'Id': 'item_42',
                'Name': '星际纪录片',
                'Type': 'Movie',
                'ProductionYear': 2025,
                'RunTimeTicks': 1200000000,
              },
            ],
          }));
          await res.close();
          return;
        }

        // Plex 模拟
        if (path == '/plex/library/sections') {
          res.statusCode = 200;
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'MediaContainer': {
              'Directory': [
                {'key': '1', 'title': '家庭电影'},
              ],
            },
          }));
          await res.close();
          return;
        }
        if (path == '/plex/library/sections/1/all') {
          res.statusCode = 200;
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'MediaContainer': {
              'totalSize': 1,
              'Metadata': [
                {
                  'ratingKey': '99',
                  'title': '海岸线航拍',
                  'year': 2024,
                  'thumb': '/library/metadata/99/thumb/1',
                  'Media': [
                    {
                      'Part': [
                        {'key': '/library/parts/9901/file.mp4'},
                      ],
                    },
                  ],
                },
              ],
            },
          }));
          await res.close();
          return;
        }

        res.statusCode = HttpStatus.notFound;
        await res.close();
      });
    });

    tearDown(() async {
      await service.dispose();
      await mockServer.close(force: true);
    });

    test('ManifestValidator 放行声明了正规网络协议的 catalog 视频源', () {
      const manifest = SourceManifest(
        id: 'nas.home.dav',
        name: '家庭 NAS',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {
          'protocol': 'webdav',
          'serverUrl': 'http://192.168.1.10:5005/videos',
        },
      );
      final validation = ManifestValidator.validateSource(manifest);
      expect(validation.isValid, isTrue, reason: validation.errors.join(','));
    });

    test('WebDAV 支持 Basic Auth 目录枚举、子目录分类与带鉴权头流地址提取', () async {
      final manifest = SourceManifest(
        id: 'nas.webdav.test',
        name: '群晖 WebDAV',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {
          'protocol': 'webdav',
          'serverUrl': '$baseUrl/dav/movies',
          'username': 'admin',
          'password': 'pass123',
        },
      );

      final tabs = await service.loadHomeTabs(manifest);
      expect(tabs.length, equals(2));
      expect(tabs.first.title, equals('根目录'));
      expect(tabs[1].title, equals('科幻片'));

      final rootPage = await service.loadSectionPage(manifest, tabs.first.target);
      expect(rootPage.allItems.length, equals(1));
      final item = rootPage.allItems.first;
      expect(item.title, equals('Travel Vlog'));
      expect(item.badge, equals('MP4'));
      expect(item.subtitle, equals('10.0 MB'));
      expect(
        item.playStream?.headers['Authorization'],
        equals('Basic ${base64Encode(utf8.encode('admin:pass123'))}'),
      );

      final scifiPage = await service.loadSectionPage(manifest, tabs[1].target);
      expect(scifiPage.allItems.first.title, equals('Odyssey'));
    });

    test('Emby / Jellyfin 支持账号登录换取 Token、视图分类与媒体直链拼装', () async {
      final manifest = SourceManifest(
        id: 'emby.home.test',
        name: 'Emby 影库',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {
          'protocol': 'emby',
          'serverUrl': '$baseUrl/emby',
          'username': 'alice',
          'password': 'secret',
        },
      );

      final tabs = await service.loadHomeTabs(manifest);
      expect(tabs.map((e) => e.title), containsAll(['电影库', '纪录片']));

      final page = await service.loadSectionPage(manifest, tabs.first.target);
      expect(page.allItems.length, equals(1));
      final movie = page.allItems.first;
      expect(movie.title, equals('星际纪录片'));
      expect(movie.cover?.url, contains('api_key=emby_tok_888'));
      expect(movie.playStream?.url, contains('/Videos/item_42/stream'));
      expect(movie.playStream?.headers['X-Emby-Token'], equals('emby_tok_888'));
    });

    test('Plex 支持 X-Plex-Token 拉取片库分类与媒体播放流', () async {
      final manifest = SourceManifest(
        id: 'plex.home.test',
        name: 'Plex 媒体库',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        config: {
          'protocol': 'plex',
          'serverUrl': '$baseUrl/plex',
          'apiKey': 'plex_token_xyz',
        },
      );

      final tabs = await service.loadHomeTabs(manifest);
      expect(tabs.first.title, equals('家庭电影'));

      final page = await service.loadSectionPage(manifest, tabs.first.target);
      expect(page.allItems.first.title, equals('海岸线航拍'));
      expect(page.allItems.first.playStream?.url, contains('X-Plex-Token=plex_token_xyz'));
    });
  });
}
