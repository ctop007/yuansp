import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

import 'package:yuansp_app/app/app.dart';
import 'package:yuansp_app/core/database/app_database.dart';
import 'package:yuansp_app/core/network/ysp_network_image.dart';
import 'package:yuansp_app/core/providers/app_providers.dart';
import 'package:yuansp_app/core/storage/device_storage_service.dart';
import 'package:yuansp_app/shared/widgets/media_cover_image.dart';

/// 用于 Widget 测试的隔离本地存储服务桩实现（避免触碰宿主机文件系统）。
class _MockDeviceStorageService extends DeviceStorageService {
  @override
  Future<VideoScanResult> scanDeviceVideos() async {
    return const VideoScanResult(
      permissionDenied: false,
      items: [
        DeviceVideoItem(
          id: 'vid_1',
          path: '/storage/emulated/0/Movies/sample_clip.mp4',
          title: 'sample_clip.mp4',
          folderName: 'Movies',
          sizeBytes: 4200000,
          durationMs: 32000,
          width: 1080,
          height: 1920,
          modifiedMs: 1733500000000,
        ),
      ],
    );
  }

  @override
  Future<DownloadScanResult> scanDownloadDirectorySources() async {
    return const DownloadScanResult(
      directoryPath: '/storage/emulated/0/Download',
      hasAllFilesAccess: true,
      files: [],
    );
  }
}

void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('YuanspApp v3.0 无底部导航极简架构与封面解密测试', () {
    Widget buildTestHost({
      required AppDatabase db,
      required Size viewportSize,
      required Directory tempRoot,
    }) {
      return MediaQuery(
        data: MediaQueryData(size: viewportSize),
        child: ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            appRuntimeDirsProvider.overrideWithValue(
              AppRuntimeDirs(
                proxyCacheDir: tempRoot,
                downloadDir: tempRoot,
              ),
            ),
            jsRuntimeBridgeProvider.overrideWithValue(NoopJsRuntimeBridge()),
            deviceStorageServiceProvider.overrideWithValue(
              _MockDeviceStorageService(),
            ),
          ],
          child: const YuanspApp(),
        ),
      );
    }

    Future<void> cleanupTreeAndDb(
      WidgetTester tester,
      AppDatabase db,
      Directory tempRoot,
    ) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() async {
        await db.close();
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });
    }

    testWidgets('首页无底部与侧边导航栏，支持顶部来源切换条与右上角菜单进入二级设置页', (
      tester,
    ) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final tempRoot = Directory.systemTemp.createTempSync('ysp_wt_phone_');

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestHost(
          db: db,
          viewportSize: const Size(390, 844),
          tempRoot: tempRoot,
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // 验证彻底移除了底部导航栏与侧边导航栏
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);

      // 验证顶部标题、来源切换胶囊与本地视频列表
      expect(find.text('猿视频'), findsOneWidget);
      expect(find.text('本地'), findsOneWidget);
      expect(find.text('导入'), findsOneWidget);
      expect(find.text('sample_clip'), findsOneWidget);

      // 打开右上角「⋯」更多菜单，进入二级「设置」页
      await tester.tap(find.byTooltip('更多菜单'));
      await tester.pumpAndSettle();
      expect(find.text('扫描下载目录导入源'), findsOneWidget);
      expect(find.text('管理解析源'), findsOneWidget);
      expect(find.text('下载管理'), findsOneWidget);
      expect(find.text('观看历史'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);

      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();

      // 验证二级设置页无收藏卡片且可切换深色主题
      expect(find.text('我的收藏'), findsNothing);
      expect(find.text('外观主题'), findsOneWidget);
      await tester.tap(find.text('深色'));
      await tester.pumpAndSettle();
      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, equals(ThemeMode.dark));

      // 验证二级设置页可通过返回按钮回到首页
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('猿视频'), findsOneWidget);

      await cleanupTreeAndDb(tester, db, tempRoot);
    });

    testWidgets('平板宽屏同样保持无底部/侧边导航的极简顶部切换设计', (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final tempRoot = Directory.systemTemp.createTempSync('ysp_wt_tablet_');

      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestHost(
          db: db,
          viewportSize: const Size(1024, 768),
          tempRoot: tempRoot,
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('猿视频'), findsOneWidget);
      expect(find.text('sample_clip'), findsOneWidget);

      await cleanupTreeAndDb(tester, db, tempRoot);
    });

    test('MediaCoverImage.encodeResource 与 decodeFlexible 支持普通地址及加密配置双向编解码', () {
      // 1. 纯 URL 编解码
      const plainUrl = 'https://cdn.example.com/poster.jpg';
      final encodedPlain = MediaCoverImage.encodeResource(
        const MediaResource(url: plainUrl),
      );
      expect(encodedPlain, equals(plainUrl));
      expect(MediaCoverImage.decodeFlexible(encodedPlain)?.url, equals(plainUrl));

      // 2. 本地路径编解码
      const localPath = '/storage/emulated/0/Movies/cover.jpg';
      expect(
        MediaCoverImage.decodeFlexible(localPath)?.url,
        equals(localPath),
      );

      // 3. 携带请求头与 AES-CBC 解密配置的资源双向序列化
      const encryptedCover = MediaResource(
        url: 'https://cdn.example.com/secret.img',
        headers: {'Referer': 'https://origin.example/'},
        decrypt: MediaDecryptSpec(
          algorithm: MediaDecryptAlgorithm.aesCbc,
          key: 'f5d965df75336270',
          iv: '97b60394abc2fbe1',
          headerMagicCheck: true,
        ),
      );
      final encodedJson = MediaCoverImage.encodeResource(encryptedCover);
      expect(encodedJson, isNotNull);
      expect(encodedJson!.startsWith('{'), isTrue);

      final decoded = MediaCoverImage.decodeFlexible(encodedJson);
      expect(decoded, isNotNull);
      expect(decoded!.url, equals(encryptedCover.url));
      expect(decoded.headers['Referer'], equals('https://origin.example/'));
      expect(decoded.decrypt?.algorithm, equals(MediaDecryptAlgorithm.aesCbc));
      expect(decoded.decrypt?.key, equals('f5d965df75336270'));
      expect(decoded.decrypt?.iv, equals('97b60394abc2fbe1'));
    });

    testWidgets('YspDecryptedImageProvider 可在后台 Isolate 正常解密 AES-128-CBC 图片', (
      tester,
    ) async {
      final tempDir = Directory.systemTemp.createTempSync('ysp_img_dec_');
      try {
        // 最小合法 1x1 像素透明 PNG 明文字节
        final plainPng = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
          ),
        );
        const spec = MediaDecryptSpec(
          algorithm: MediaDecryptAlgorithm.aesCbc,
          key: 'f5d965df75336270',
          iv: '97b60394abc2fbe1',
          headerMagicCheck: true,
        );
        final encrypted = MediaDecryptor.encryptBytes(plainPng, spec);
        final cipherFile = File('${tempDir.path}/encrypted_cover.jpg')
          ..writeAsBytesSync(encrypted, flush: true);

        final provider = YspDecryptedImageProvider(
          MediaResource(url: cipherFile.path, decrypt: spec),
          diskCacheDir: Directory('${tempDir.path}/cache'),
        );

        final image = await tester.runAsync(() async {
          final completer = Completer<ui.Image>();
          final stream = provider.resolve(ImageConfiguration.empty);
          late final ImageStreamListener listener;
          listener = ImageStreamListener(
            (info, _) {
              stream.removeListener(listener);
              completer.complete(info.image);
            },
            onError: (err, st) {
              stream.removeListener(listener);
              completer.completeError(err, st);
            },
          );
          stream.addListener(listener);
          return completer.future;
        });

        expect(image, isNotNull);
        expect(image!.width, equals(1));
        expect(image.height, equals(1));
        image.dispose();
      } finally {
        await tester.runAsync(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      }
    });
  });
}
