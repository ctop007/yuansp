import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:ysp_proxy/ysp_proxy.dart';

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/providers/app_providers.dart';

/// 猿视频应用主入口：完成媒体内核、桌面窗口、本地代理网关、数据库及内置合法演示源引导初始化。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化 libmpv 媒体播放内核
  try {
    MediaKit.ensureInitialized();
  } catch (_) {
    // 若在特殊测试或受限平台无原生库，播放器控制器内部会优雅兜底
  }

  // 桌面端（macOS / Windows / Linux）初始化窗口属性
  if (!kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux)) {
    try {
      // ignore: deprecated_member_use
      await windowManager.ensureInitialized();
      // ignore: deprecated_member_use
      const windowOptions = WindowOptions(
        size: Size(1180, 760),
        minimumSize: Size(800, 560),
        center: true,
        title: '猿视频 · YuanSP',
      );
      // ignore: deprecated_member_use
      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        // ignore: deprecated_member_use
        await windowManager.show();
        // ignore: deprecated_member_use
        await windowManager.focus();
      });
    } catch (_) {
      // 忽略桌面窗口插件在特定环境中的异常
    }
  }

  // 初始化应用持久目录与本地媒体代理服务
  final runtimeDirs = await _prepareRuntimeDirs();
  final proxyServer = LocalMediaProxyServerImpl(
    rootDir: runtimeDirs.proxyCacheDir,
  );
  try {
    await proxyServer.start(preferredPort: 8801);
  } catch (_) {
    // 代理服务绑定失败时由各播放器和图片组件自行降级直连
  }

  // 初始化 Drift 数据库并恢复历史下载任务
  final database = AppDatabase();
  List<DownloadTaskRecord> initialDownloads = const [];
  try {
    final records = await database.getAllDownloadRecords();
    initialDownloads = records.map(downloadRecordToTask).toList();
  } catch (_) {}

  // 首次安装空库时预装 3 个合法合规开箱即播内置演示源
  await _seedBuiltinDemoSourcesIfNeeded(database);

  runApp(
    ProviderScope(
      overrides: [
        appRuntimeDirsProvider.overrideWithValue(runtimeDirs),
        appDatabaseProvider.overrideWithValue(database),
        mediaProxyProvider.overrideWithValue(proxyServer),
        initialDownloadTasksProvider.overrideWithValue(initialDownloads),
      ],
      child: const YuanspApp(),
    ),
  );
}

Future<AppRuntimeDirs> _prepareRuntimeDirs() async {
  Directory baseDir;
  try {
    baseDir = await getApplicationSupportDirectory();
  } catch (_) {
    baseDir = Directory('${Directory.systemTemp.path}/yuansp_261206');
  }
  final proxyDir = Directory('${baseDir.path}/proxy_cache');
  final downloadDir = Directory('${baseDir.path}/downloads');
  if (!await proxyDir.exists()) {
    await proxyDir.create(recursive: true);
  }
  if (!await downloadDir.exists()) {
    await downloadDir.create(recursive: true);
  }
  return AppRuntimeDirs(
    proxyCacheDir: proxyDir,
    downloadDir: downloadDir,
  );
}

Future<void> _seedBuiltinDemoSourcesIfNeeded(AppDatabase db) async {
  const seedFlagKey = 'yuansp_builtin_seeded_v1';
  try {
    final prefs = await SharedPreferences.getInstance();
    final alreadySeeded = prefs.getBool(seedFlagKey) ?? false;
    if (alreadySeeded) return;

    final existing = await db.getAllInstalledSources();
    if (existing.isNotEmpty) {
      await prefs.setBool(seedFlagKey, true);
      return;
    }

    const builtinAssets = [
      'assets/builtin/demos/blender-open-movies.ysp.json',
      'assets/builtin/demos/open-shorts-feed.ysp.json',
      'assets/builtin/demos/iptv-sample.ysp.json',
    ];

    final now = DateTime.now();
    for (var i = 0; i < builtinAssets.length; i++) {
      try {
        final rawText = await rootBundle.loadString(builtinAssets[i]);
        final decoded = jsonDecode(rawText);
        if (decoded is! Map<String, dynamic>) continue;
        final manifest = SourceManifest.fromJson(decoded);
        if (!ManifestValidator.validateSource(manifest).isValid) continue;

        final sha = ManifestValidator.computeSha256Text(rawText);
        await db.upsertInstalledSource(
          InstalledSourcesCompanion(
            id: drift.Value(manifest.id),
            name: drift.Value(manifest.name),
            version: drift.Value(manifest.version),
            engineType: drift.Value(manifest.engineType.name),
            manifestJson: drift.Value(jsonEncode(manifest.toJson())),
            repoUrl: const drift.Value(null),
            sha256: drift.Value(sha),
            enabled: const drift.Value(true),
            isHidden: const drift.Value(false),
            sortOrder: drift.Value(i),
            installedAt: drift.Value(now),
            updatedAt: drift.Value(now),
          ),
        );
      } catch (_) {
        // 单个资产读取异常不影响其余演示源初始化
      }
    }

    await prefs.setBool(seedFlagKey, true);
  } catch (_) {}
}
