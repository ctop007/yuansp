import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

void main() {
  group('GitHubRepoServiceImpl 测试', () {
    late HttpServer mockServer;
    late String mockBase;

    setUp(() async {
      mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      mockBase = 'http://127.0.0.1:${mockServer.port}';
    });

    tearDown(() async {
      await mockServer.close(force: true);
    });

    test('支持 GitHub 镜像 URL 拼接、容灾切换、相对路径解析、SHA-256 校验与 Release 更新检查', () async {
      expect(
        GitHubRepoServiceImpl.applyMirror(
          'https://raw.githubusercontent.com/org/repo/main/index.json',
          'https://mirror.ghproxy.com/',
        ),
        equals(
          'https://mirror.ghproxy.com/https://raw.githubusercontent.com/org/repo/main/index.json',
        ),
      );
      expect(
        GitHubRepoServiceImpl.applyMirror(
          'https://github.com/org/repo/releases/download/v1.0/app.apk',
          'https://ghfast.top',
        ),
        equals(
          'https://ghfast.top/https://github.com/org/repo/releases/download/v1.0/app.apk',
        ),
      );

      final validSourceJson = jsonEncode({
        'id': 'demo.open',
        'name': '开源电影测试',
        'version': '2.1.0',
        'engineType': 'catalog',
        'config': {
          'items': [
            {'id': 'm1', 'title': '开源电影'},
          ],
        },
      });
      final validSha = ManifestValidator.computeSha256Text(validSourceJson);

      final tamperedSourceJson = jsonEncode({
        'id': 'demo.bad',
        'name': '被篡改的源',
        'version': '1.0.0',
        'engineType': 'catalog',
        'config': {
          'items': [
            {'id': 'm2', 'title': '篡改内容'},
          ],
        },
      });

      mockServer.listen((req) async {
        final path = req.uri.path;
        // 模拟镜像 1 返回 502 触发容灾切换到镜像 2
        if (path.startsWith('/m1/')) {
          req.response.statusCode = HttpStatus.badGateway;
          await req.response.close();
          return;
        }
        if (path.endsWith('/org/repo/main/index.json')) {
          req.response.write(
            jsonEncode({
              'id': 'org.repo',
              'name': '官方镜像测试仓库',
              'sources': [
                {
                  'id': 'demo.open',
                  'name': '开源电影测试',
                  'version': '2.1.0',
                  'engineType': 'catalog',
                  'url': 'sources/demo.ysp.json',
                  'sha256': validSha,
                },
                {
                  'id': 'demo.bad',
                  'name': '篡改测试源',
                  'version': '1.0.0',
                  'engineType': 'catalog',
                  'url': 'sources/tampered.ysp.json',
                  'sha256': validSha,
                },
              ],
            }),
          );
        } else if (path.endsWith('/sources/demo.ysp.json')) {
          req.response.write(validSourceJson);
        } else if (path.endsWith('/sources/tampered.ysp.json')) {
          req.response.write(tamperedSourceJson);
        } else if (path.endsWith('/repos/org/yuansp/releases/latest')) {
          req.response.write(
            jsonEncode({
              'tag_name': 'v2.2.0',
              'name': 'YuanSP 2.2.0 正式版',
              'body': '新增特性',
              'html_url': 'https://github.com/org/yuansp/releases/tag/v2.2.0',
              'assets': [
                {
                  'name': 'yuansp-release.apk',
                  'browser_download_url':
                      'https://github.com/org/yuansp/releases/download/v2.2.0/yuansp-release.apk',
                  'size': 20480000,
                },
              ],
            }),
          );
        } else if (path.endsWith('/probe')) {
          req.response.write('ok');
        }
        await req.response.close();
      });

      final repoService = GitHubRepoServiceImpl(
        probeTargetUrl: 'https://raw.githubusercontent.com/probe',
      );
      addTearDown(repoService.dispose);

      const rawRepoUrl =
          'https://raw.githubusercontent.com/org/repo/main/index.json';
      final repo = await repoService.fetchRepository(
        rawRepoUrl,
        mirrors: ['$mockBase/m1/', '$mockBase/m2/'],
      );
      expect(repo.sources, hasLength(2));
      expect(
        repo.sources.first.url,
        equals(
          'https://raw.githubusercontent.com/org/repo/main/sources/demo.ysp.json',
        ),
      );

      // SHA-256 校验通过
      final manifest = await repoService.fetchSourceContent(
        repo.sources.first,
        mirrors: ['$mockBase/m2/'],
      );
      expect(manifest.id, equals('demo.open'));

      // SHA-256 校验不符必须抛出 checksumMismatch
      await expectLater(
        () => repoService.fetchSourceContent(
          repo.sources[1],
          mirrors: ['$mockBase/m2/'],
        ),
        throwsA(
          isA<YspException>().having(
            (e) => e.code,
            'code',
            YspErrorCode.checksumMismatch,
          ),
        ),
      );

      // Release 更新判断
      final newer = await repoService.checkLatestRelease(
        'org/yuansp',
        '2.0.0',
        mirrors: ['$mockBase/m2/'],
      );
      expect(newer, isNotNull);
      expect(newer!.version, equals('2.2.0'));
      expect(newer.assets.first.name, equals('yuansp-release.apk'));

      final upToDate = await repoService.checkLatestRelease(
        'org/yuansp',
        '2.2.0',
        mirrors: ['$mockBase/m2/'],
      );
      expect(upToDate, isNull);

      // 镜像延迟测速
      final latency = await repoService.probeMirrorLatency('$mockBase/m2/');
      expect(latency, isNotNull);
      expect(latency, greaterThanOrEqualTo(0));
    });
  });

  group('OfflineDownloadServiceImpl 离线下载测试', () {
    late HttpServer mockServer;
    late String baseUrl;
    late Directory downloadRoot;

    setUp(() async {
      mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${mockServer.port}';
      downloadRoot = await Directory.systemTemp.createTemp('ysp_dl_test_');
    });

    tearDown(() async {
      await mockServer.close(force: true);
      if (await downloadRoot.exists()) {
        await downloadRoot.delete(recursive: true);
      }
    });

    test('支持 MP4 HTTP Range 断点续传与状态持久化回调', () async {
      final fullMp4 = Uint8List.fromList(
        List.generate(64 * 1024, (i) => i % 251),
      );
      final receivedRanges = <String?>[];
      var requestCount = 0;

      mockServer.listen((req) async {
        if (req.uri.path == '/movie.mp4') {
          requestCount++;
          final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
          receivedRanges.add(rangeHeader);

          if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
            final startStr = rangeHeader
                .substring('bytes='.length)
                .split('-')
                .first;
            final start = int.parse(startStr);
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-${fullMp4.length - 1}/${fullMp4.length}',
            );
            req.response.headers.set(
              HttpHeaders.contentLengthHeader,
              '${fullMp4.length - start}',
            );
            req.response.add(fullMp4.sublist(start));
            await req.response.close();
            return;
          }

          // 第一次请求先慢速发前 8KB 后等待足够时间以便触发 pause
          req.response.headers.set(
            HttpHeaders.contentLengthHeader,
            '${fullMp4.length}',
          );
          req.response.add(fullMp4.sublist(0, 8192));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 400));
          try {
            req.response.add(fullMp4.sublist(8192));
            await req.response.close();
          } on Object {
            // 暂停断开连接时静默忽略
          }
          return;
        }
        await req.response.close();
      });

      final persisted = <String, DownloadTaskRecord>{};
      final downloader = OfflineDownloadServiceImpl(
        downloadRootDir: downloadRoot,
        onTaskUpdated: (t) async => persisted[t.taskId] = t,
        onTaskDeleted: (id) async => persisted.remove(id),
      );
      addTearDown(downloader.dispose);

      final firstChunkReady = downloader.tasksStream.firstWhere(
        (list) => list.any((t) => t.downloadedBytes > 0),
      );

      final task = await downloader.enqueue(
        DownloadRequest(
          sourceId: 's1',
          videoId: 'v1',
          episodeId: 'ep1',
          title: '开源测试电影',
          stream: PlayableStream(
            url: '$baseUrl/movie.mp4',
            format: StreamFormat.mp4,
          ),
        ),
      );

      // 确保首批字节确实落盘后再触发暂停
      await firstChunkReady.timeout(const Duration(seconds: 3));
      await downloader.pause(task.taskId);
      expect(persisted[task.taskId]?.status, equals(DownloadStatus.paused));

      // 恢复下载直至完成
      await downloader.resume(task.taskId);
      await downloader.tasksStream
          .firstWhere(
            (list) => list.any(
              (t) =>
                  t.taskId == task.taskId &&
                  t.status == DownloadStatus.completed,
            ),
          )
          .timeout(const Duration(seconds: 5));

      final localPath = downloader.getCompletedLocalPath(
        's1',
        'v1',
        episodeId: 'ep1',
      );
      expect(localPath, isNotNull);
      final downloadedBytes = await File(localPath!).readAsBytes();
      expect(downloadedBytes, equals(fullMp4));
      expect(requestCount, greaterThanOrEqualTo(2));
      expect(receivedRanges.last, startsWith('bytes='));

      final usage = await downloader.getStorageUsage();
      expect(usage.completedCount, equals(1));
      expect(usage.usedBytes, equals(fullMp4.length));

      await downloader.delete(task.taskId, deleteFiles: true);
      expect(await File(localPath).exists(), isFalse);
      expect(persisted.containsKey(task.taskId), isFalse);
    });

    test('支持 HLS Master/Media Playlist 递归解析、密钥本地化、分片重试与索引离线重写', () async {
      var seg1FailOnce = true;
      final keyBytes = Uint8List.fromList([10, 20, 30, 40, 50, 60, 70, 80]);
      final seg0Bytes = Uint8List.fromList(utf8.encode('TS_SEG_0'));
      final seg1Bytes = Uint8List.fromList(utf8.encode('TS_SEG_1'));

      mockServer.listen((req) async {
        switch (req.uri.path) {
          case '/hls/master.m3u8':
            req.response.write('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=854x480
480p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=2500000,RESOLUTION=1920x1080
1080p/index.m3u8
''');
          case '/hls/1080p/index.m3u8':
            req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:10
#EXT-X-KEY:METHOD=AES-128,URI="../keys/video.key"
#EXTINF:10.0,
seg_0.ts
#EXTINF:10.0,
seg_1.ts
#EXT-X-ENDLIST
''');
          case '/hls/keys/video.key':
            req.response.add(keyBytes);
          case '/hls/1080p/seg_0.ts':
            req.response.add(seg0Bytes);
          case '/hls/1080p/seg_1.ts':
            if (seg1FailOnce) {
              seg1FailOnce = false;
              req.response.statusCode = HttpStatus.internalServerError;
            } else {
              req.response.add(seg1Bytes);
            }
          default:
            req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final downloader = OfflineDownloadServiceImpl(
        downloadRootDir: downloadRoot,
        segmentMaxRetries: 3,
      );
      addTearDown(downloader.dispose);

      final task = await downloader.enqueue(
        DownloadRequest(
          sourceId: 'hls_src',
          videoId: 'v_hls',
          episodeId: 'ep_hd',
          title: 'HLS 离线剧集',
          stream: PlayableStream(
            url: '$baseUrl/hls/master.m3u8',
            format: StreamFormat.hls,
          ),
        ),
      );

      await downloader.tasksStream
          .firstWhere(
            (list) => list.any(
              (t) =>
                  t.taskId == task.taskId &&
                  t.status == DownloadStatus.completed,
            ),
          )
          .timeout(const Duration(seconds: 5));

      final localIndex = downloader.getCompletedLocalPath(
        'hls_src',
        'v_hls',
        episodeId: 'ep_hd',
      );
      expect(localIndex, isNotNull);

      final indexContent = await File(localIndex!).readAsString();
      expect(indexContent, contains('URI="key_0.key"'));
      expect(indexContent, contains('seg_00000.ts'));
      expect(indexContent, contains('seg_00001.ts'));
      expect(indexContent, isNot(contains('http://')));

      final taskDir = File(localIndex).parent;
      expect(
        await File('${taskDir.path}/key_0.key').readAsBytes(),
        equals(keyBytes),
      );
      expect(
        await File('${taskDir.path}/seg_00000.ts').readAsBytes(),
        equals(seg0Bytes),
      );
      expect(
        await File('${taskDir.path}/seg_00001.ts').readAsBytes(),
        equals(seg1Bytes),
      );
    });
  });

  group('DlnaCastServiceImpl SSDP 解析与 SOAP 控屏测试', () {
    test('正确构造 SSDP M-SEARCH 报文、解析响应及设备描述 XML', () {
      final packet = DlnaCastServiceImpl.buildSsdpSearchPacket();
      expect(packet, contains('M-SEARCH * HTTP/1.1'));
      expect(packet, contains('HOST: 239.255.255.250:1900'));
      expect(packet, contains('ST: urn:schemas-upnp-org:service:AVTransport:1'));

      const rawSsdpResp = 'HTTP/1.1 200 OK\r\n'
          'LOCATION: http://192.168.1.50:49152/description.xml\r\n'
          'USN: uuid:tv-001::urn:schemas-upnp-org:service:AVTransport:1\r\n'
          'ST: urn:schemas-upnp-org:service:AVTransport:1\r\n\r\n';
      final parsed = DlnaCastServiceImpl.parseSsdpResponse(rawSsdpResp);
      expect(
        parsed['LOCATION'],
        equals('http://192.168.1.50:49152/description.xml'),
      );

      const deviceXml = '''
<?xml version="1.0"?>
<root xmlns="urn:schemas-upnp-org:device-1-0">
  <device>
    <friendlyName>客厅智能电视</friendlyName>
    <manufacturer>OpenTV</manufacturer>
    <serviceList>
      <service>
        <serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>
        <controlURL>/upnp/control/AVTransport1</controlURL>
      </service>
    </serviceList>
  </device>
</root>
''';
      final device = DlnaCastServiceImpl.parseDeviceDescriptionXml(
        deviceXml,
        locationUrl: 'http://192.168.1.50:49152/description.xml',
        usn: parsed['USN']!,
      );
      expect(device, isNotNull);
      expect(device!.friendlyName, equals('客厅智能电视'));
      expect(device.manufacturer, equals('OpenTV'));
      expect(
        device.controlUrl,
        equals('http://192.168.1.50:49152/upnp/control/AVTransport1'),
      );

      expect(
        DlnaCastServiceImpl.formatDlnaDuration(
          const Duration(hours: 1, minutes: 5, seconds: 9),
        ),
        equals('01:05:09'),
      );
    });

    test('通过本地 Mock HttpServer 验证 SetAVTransportURI / Play / Pause / Seek / Stop SOAP 请求', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      final capturedActions = <String>[];
      final capturedBodies = <String>[];

      server.listen((req) async {
        final soapAction = req.headers.value('soapaction') ?? '';
        final body = await utf8.decoder.bind(req).join();
        capturedActions.add(soapAction);
        capturedBodies.add(body);
        req.response.statusCode = HttpStatus.ok;
        req.response.write('<s:Envelope/>');
        await req.response.close();
      });

      final dlna = DlnaCastServiceImpl();
      addTearDown(dlna.dispose);

      final device = DlnaDevice(
        usn: 'uuid:mock-tv',
        friendlyName: '测试电视',
        locationUrl: 'http://127.0.0.1:${server.port}/desc.xml',
        controlUrl: 'http://127.0.0.1:${server.port}/ctrl',
      );

      await dlna.castMedia(
        device,
        const PlayableStream(url: 'https://cdn.example/video.mp4'),
        title: '测试影片 & <HD>',
      );
      await dlna.pause(device);
      await dlna.seek(device, const Duration(minutes: 2, seconds: 30));
      await dlna.stop(device);

      expect(capturedActions, [
        '"urn:schemas-upnp-org:service:AVTransport:1#SetAVTransportURI"',
        '"urn:schemas-upnp-org:service:AVTransport:1#Play"',
        '"urn:schemas-upnp-org:service:AVTransport:1#Pause"',
        '"urn:schemas-upnp-org:service:AVTransport:1#Seek"',
        '"urn:schemas-upnp-org:service:AVTransport:1#Stop"',
      ]);

      expect(capturedBodies[0], contains('https://cdn.example/video.mp4'));
      expect(capturedBodies[0], contains('测试影片 &amp;amp; &amp;lt;HD&amp;gt;'));
      expect(capturedBodies[3], contains('<Target>00:02:30</Target>'));
    });
  });
}
