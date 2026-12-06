import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/backup/backup_restore_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';

/// 应用纯本地偏好设置、GitHub 镜像测速、全量备份恢复与开源版本更新检查页面。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final Map<String, int?> _mirrorLatencies = {};
  final Set<String> _probingMirrors = {};
  bool _probingAll = false;
  bool _checkingUpdate = false;
  bool _backingUp = false;
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _packageInfo = info);
    } catch (_) {}
  }

  Future<void> _update(AppSettings Function(AppSettings s) updater) async {
    await ref.read(appSettingsProvider.notifier).updateSettings(updater);
  }

  // ==================== GitHub 镜像加速测速 ====================

  Future<void> _probeAllMirrors(AppSettings settings) async {
    final targets = <String>['', ...settings.customMirrors];
    setState(() {
      _probingAll = true;
      _probingMirrors
        ..clear()
        ..addAll(targets);
    });

    final service = ref.read(githubRepoServiceProvider);
    await Future.wait(
      targets.map((prefix) async {
        int? latency;
        try {
          latency = await service.probeMirrorLatency(prefix);
        } catch (_) {
          latency = null;
        }
        if (mounted) {
          setState(() {
            _mirrorLatencies[prefix] = latency;
            _probingMirrors.remove(prefix);
          });
        }
      }),
    );

    if (mounted) {
      setState(() => _probingAll = false);
    }
  }

  Future<void> _showAddMirrorDialog(AppSettings settings) async {
    final ctrl = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('添加自定义 GitHub 镜像前缀'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: '镜像前缀 URL',
              hintText: 'https://ghproxy.example.com/',
              border: const OutlineInputBorder(),
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                var val = ctrl.text.trim();
                if (!val.startsWith('http://') && !val.startsWith('https://')) {
                  setDialogState(() => error = '请以 https:// 或 http:// 开头');
                  return;
                }
                if (!val.endsWith('/')) val = '$val/';
                if (settings.customMirrors.contains(val)) {
                  setDialogState(() => error = '该镜像节点已在列表中');
                  return;
                }
                await _update(
                  (s) => s.copyWith(customMirrors: [...s.customMirrors, val]),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  // ==================== 本地缓存清理 ====================

  Future<void> _clearCaches() async {
    try {
      await ref.read(mediaProxyProvider).cleanupTempFiles();
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已清理本地图片缓存与代理临时文件')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('清理缓存异常：$e')),
        );
      }
    }
  }

  // ==================== 全量 JSON 导出备份与恢复 ====================

  BackupRestoreService _createBackupService() {
    return BackupRestoreService(
      database: ref.read(appDatabaseProvider),
      settingsNotifier: ref.read(appSettingsProvider.notifier),
      readSettings: () => ref.read(appSettingsProvider).value,
      appVersion: _packageInfo?.version ?? '2.0.0',
    );
  }

  Future<String> _buildBackupJsonString(AppSettings settings) {
    return _createBackupService().exportToJsonString(settings: settings);
  }

  Future<void> _exportBackup(AppSettings settings, {required bool share}) async {
    setState(() => _backingUp = true);
    try {
      final jsonStr = await _buildBackupJsonString(settings);
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final fileName = 'yuansp_backup_$stamp.ysp-backup.json';

      if (share) {
        final tempFile = File('${Directory.systemTemp.path}/$fileName');
        await tempFile.writeAsBytes(bytes);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(tempFile.path)],
            subject: '猿视频全量配置与源备份',
          ),
        );
      } else {
        final savedUri = await FilePicker.saveFile(
          dialogTitle: '保存猿视频全量备份文件',
          fileName: fileName,
          bytes: bytes,
          mimeType: 'application/json',
        );
        if (savedUri != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('本地全量备份文件保存成功')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出备份失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _importBackup() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '选择猿视频备份 JSON 文件',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (files.isEmpty) return;

      final picked = files.first;
      final bytes = await picked.readAsBytes();
      final raw = utf8.decode(bytes, allowMalformed: true);

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无效的备份文件格式')),
          );
        }
        return;
      }

      final isStandardV1 = decoded['format'] == BackupSnapshot.currentFormat;
      final isLegacyCompat = decoded['app'] == 'yuansp';
      if (!isStandardV1 && !isLegacyCompat) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未识别的猿视频备份文件格式')),
          );
        }
        return;
      }

      if (!mounted) return;
      var restoreMode = BackupRestoreMode.merge;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('确认从备份恢复数据'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('备份导出时间：${decoded['exportedAt'] ?? '未知'}'),
                const SizedBox(height: 12),
                SegmentedButton<BackupRestoreMode>(
                  segments: const [
                    ButtonSegment(
                      value: BackupRestoreMode.merge,
                      label: Text('合并保留'),
                    ),
                    ButtonSegment(
                      value: BackupRestoreMode.overwrite,
                      label: Text('覆盖还原'),
                    ),
                  ],
                  selected: {restoreMode},
                  onSelectionChanged: (set) {
                    setDialogState(() => restoreMode = set.first);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  restoreMode == BackupRestoreMode.merge
                      ? '合并模式将保留本地已有内容，仅补充或更新冲突项。'
                      : '覆盖模式将先清空当前本地仓库、源、收藏与历史，再全量还原。',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('确认恢复'),
              ),
            ],
          ),
        ),
      );
      if (confirm != true) return;

      if (isStandardV1) {
        final result = await _createBackupService().restoreFromJsonString(
          raw,
          mode: restoreMode,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '恢复成功：仓库 ${result.reposCount} 个、源 ${result.sourcesCount} 个、收藏 ${result.favoritesCount} 条、历史 ${result.historiesCount} 条',
              ),
            ),
          );
        }
        return;
      }

      // 向下兼容旧结构格式
      final db = ref.read(appDatabaseProvider);
      if (decoded['settings'] is Map<String, dynamic>) {
        final restored = AppSettings.fromJson(
          decoded['settings'] as Map<String, dynamic>,
        );
        await _update((_) => restored);
      }

      final repos = decoded['subscribedRepos'];
      if (repos is List) {
        for (final r in repos) {
          if (r is! Map) continue;
          final map = Map<String, dynamic>.from(r);
          await db.upsertSubscribedRepo(
            SubscribedReposCompanion(
              url: drift.Value(map['url']?.toString() ?? ''),
              repoId: drift.Value(map['repoId']?.toString() ?? 'repo'),
              name: drift.Value(map['name']?.toString() ?? '仓库'),
              description: drift.Value(map['description']?.toString() ?? ''),
              mirrorsJson: drift.Value(map['mirrorsJson']?.toString() ?? '[]'),
              sourceCount: drift.Value((map['sourceCount'] as num?)?.toInt() ?? 0),
              enabled: drift.Value((map['enabled'] as bool?) ?? true),
              lastSyncedAt: drift.Value(
                DateTime.tryParse(map['lastSyncedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
        }
      }

      final sources = decoded['installedSources'];
      if (sources is List) {
        for (final s in sources) {
          if (s is! Map) continue;
          final map = Map<String, dynamic>.from(s);
          await db.upsertInstalledSource(
            InstalledSourcesCompanion(
              id: drift.Value(map['id']?.toString() ?? ''),
              name: drift.Value(map['name']?.toString() ?? ''),
              version: drift.Value(map['version']?.toString() ?? '1.0.0'),
              engineType: drift.Value(map['engineType']?.toString() ?? 'catalog'),
              manifestJson: drift.Value(map['manifestJson']?.toString() ?? '{}'),
              repoUrl: drift.Value(map['repoUrl']?.toString()),
              sha256: drift.Value(map['sha256']?.toString()),
              enabled: drift.Value((map['enabled'] as bool?) ?? true),
              isHidden: drift.Value((map['isHidden'] as bool?) ?? false),
              sortOrder: drift.Value((map['sortOrder'] as num?)?.toInt() ?? 0),
              installedAt: drift.Value(
                DateTime.tryParse(map['installedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: drift.Value(
                DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
        }
      }

      final histories = decoded['watchHistories'];
      if (histories is List) {
        for (final h in histories) {
          if (h is! Map) continue;
          final map = Map<String, dynamic>.from(h);
          await db.upsertWatchHistory(
            WatchHistoriesCompanion(
              id: drift.Value(map['id']?.toString() ?? ''),
              sourceId: drift.Value(map['sourceId']?.toString() ?? ''),
              videoId: drift.Value(map['videoId']?.toString() ?? ''),
              title: drift.Value(map['title']?.toString() ?? ''),
              coverUrl: drift.Value(map['coverUrl']?.toString()),
              episodeId: drift.Value(map['episodeId']?.toString() ?? ''),
              episodeTitle: drift.Value(map['episodeTitle']?.toString() ?? ''),
              routeIndex: drift.Value((map['routeIndex'] as num?)?.toInt() ?? 0),
              positionMs: drift.Value((map['positionMs'] as num?)?.toInt() ?? 0),
              durationMs: drift.Value((map['durationMs'] as num?)?.toInt() ?? 0),
              isShortVideo: drift.Value((map['isShortVideo'] as bool?) ?? false),
              extraJson: drift.Value(map['extraJson']?.toString() ?? '{}'),
              updatedAt: drift.Value(
                DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
        }
      }

      final favorites = decoded['favorites'];
      if (favorites is List) {
        final existingFavIds = (await db.watchFavoritesStream().first)
            .map((e) => e.id)
            .toSet();
        for (final f in favorites) {
          if (f is! Map) continue;
          final map = Map<String, dynamic>.from(f);
          final id = map['id']?.toString() ?? '';
          if (id.isEmpty || existingFavIds.contains(id)) continue;
          await db.toggleFavorite(
            FavoritesCompanion(
              id: drift.Value(id),
              sourceId: drift.Value(map['sourceId']?.toString() ?? ''),
              videoId: drift.Value(map['videoId']?.toString() ?? ''),
              title: drift.Value(map['title']?.toString() ?? ''),
              coverUrl: drift.Value(map['coverUrl']?.toString()),
              subtitle: drift.Value(map['subtitle']?.toString()),
              score: drift.Value(map['score']?.toString()),
              isShortVideo: drift.Value((map['isShortVideo'] as bool?) ?? false),
              pinned: drift.Value((map['pinned'] as bool?) ?? false),
              extraJson: drift.Value(map['extraJson']?.toString() ?? '{}'),
              createdAt: drift.Value(
                DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
        }
      }

      final searches = decoded['searchHistories'];
      if (searches is List) {
        for (final s in searches) {
          if (s is! Map) continue;
          final kw = s['keyword']?.toString() ?? '';
          if (kw.isNotEmpty) {
            await db.addSearchKeyword(kw);
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('全量备份数据恢复成功！')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('恢复备份失败：$e')),
        );
      }
    }
  }

  // ==================== 开源检查更新 ====================

  Future<void> _editReleaseRepoAndCheck(AppSettings settings) async {
    final ctrl = TextEditingController(text: settings.githubReleaseRepo);
    final shouldCheck = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('检查 GitHub 开源版本更新'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'GitHub 仓库（owner/repo）',
            hintText: '例如：yuansp/yuansp-flutter',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('保存并检查'),
          ),
        ],
      ),
    );
    final repo = ctrl.text.trim();
    ctrl.dispose();
    if (shouldCheck != true) return;
    if (repo.isEmpty || !repo.contains('/')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请输入格式如 owner/repo 的 GitHub 仓库标识')),
        );
      }
      return;
    }

    await _update((s) => s.copyWith(githubReleaseRepo: repo));
    await _checkAppUpdate(repo, settings);
  }

  Future<void> _checkAppUpdate(String repo, AppSettings settings) async {
    setState(() => _checkingUpdate = true);
    try {
      final currentVer = _packageInfo?.version ?? '2.0.0';
      final mirrors = <String>[
        if (settings.githubMirrorPrefix.isNotEmpty) settings.githubMirrorPrefix,
        ...settings.customMirrors,
      ];
      final info = await ref.read(githubRepoServiceProvider).checkLatestRelease(
            repo,
            currentVer,
            mirrors: mirrors,
          );
      if (!mounted) return;
      setState(() => _checkingUpdate = false);

      if (info == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('当前版本 v$currentVer 已是最新，未检测到新版 Release')),
        );
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('发现新版本 ${info.tagName}'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (info.title.isNotEmpty)
                    Text(
                      info.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  if (info.publishedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 8),
                      child: Text(
                        '发布时间：${info.publishedAt}',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ),
                  if (info.releaseNotes.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        info.releaseNotes,
                        style: const TextStyle(fontSize: 12.5, height: 1.45),
                      ),
                    ),
                  if (info.assets.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      '可用安装包资产：',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    ...info.assets.map((asset) {
                      final mb =
                          (asset.sizeBytes / (1024 * 1024)).toStringAsFixed(1);
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.archive_outlined, size: 18),
                        title: Text(asset.name),
                        subtitle: Text('$mb MB'),
                        trailing: const Icon(Icons.download_rounded, size: 18),
                        onTap: () async {
                          final uri = Uri.tryParse(asset.downloadUrl);
                          if (uri != null) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('稍后再说'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final uri = Uri.tryParse(info.htmlUrl);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('前往 GitHub Release'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _checkingUpdate = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('检查更新失败：$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsAsync = ref.watch(appSettingsProvider);
    final settings = settingsAsync.value ?? const AppSettings();

    final versionLabel = _packageInfo != null
        ? 'v${_packageInfo!.version} (${_packageInfo!.buildNumber})'
        : 'v2.0.0';

    return Scaffold(
      appBar: AppBar(title: const Text('应用设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
        children: [
          // 1. 外观与主题
          const _SettingsGroupTitle(title: '外观与显示', icon: Icons.palette_outlined),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('应用主题模式'),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded, size: 17),
                          label: Text('跟随系统'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded, size: 17),
                          label: Text('浅色'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded, size: 17),
                          label: Text('深色'),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (set) {
                        _update((s) => s.copyWith(themeMode: set.first));
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 2. 播放与手势体验
          const _SettingsGroupTitle(
            title: '播放与手势体验',
            icon: Icons.smart_display_outlined,
          ),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('长按倍速快进倍率'),
                      const Spacer(),
                      Text(
                        '${settings.longPressSpeed.toStringAsFixed(1)}x',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.longPressSpeed.clamp(1.5, 5.0),
                    min: 1.5,
                    max: 5.0,
                    divisions: 7,
                    onChanged: (v) {
                      _update((s) => s.copyWith(longPressSpeed: v));
                    },
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Expanded(child: Text('横滑快进灵敏度（滑满屏跨度）')),
                        SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 30, label: Text('30s')),
                            ButtonSegment(value: 60, label: Text('60s')),
                            ButtonSegment(value: 180, label: Text('180s')),
                          ],
                          selected: {
                            {30, 60, 180}.contains(
                                    settings.swipeSeekSensitivitySec)
                                ? settings.swipeSeekSensitivitySec
                                : 60,
                          },
                          onSelectionChanged: (set) {
                            _update(
                              (s) => s.copyWith(
                                swipeSeekSensitivitySec: set.first,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('竖屏允许横向滑屏快进'),
                    value: settings.enablePortraitSwipeSeek,
                    onChanged: (v) => _update(
                      (s) => s.copyWith(enablePortraitSwipeSeek: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('播完自动连播下一集'),
                    value: settings.autoPlayNext,
                    onChanged: (v) =>
                        _update((s) => s.copyWith(autoPlayNext: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('默认单集循环播放'),
                    value: settings.loopPlay,
                    onChanged: (v) => _update((s) => s.copyWith(loopPlay: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('优先使用本地离线缓存起播'),
                    subtitle: const Text('若该集已下载完成，自动免流量秒播本地文件'),
                    value: settings.autoUseOfflineCache,
                    onChanged: (v) =>
                        _update((s) => s.copyWith(autoUseOfflineCache: v)),
                  ),
                  const Divider(),
                  _DefaultSkipRow(
                    label: '默认跳过片头',
                    seconds: settings.defaultSkipIntroSec,
                    onChanged: (v) =>
                        _update((s) => s.copyWith(defaultSkipIntroSec: v)),
                  ),
                  _DefaultSkipRow(
                    label: '默认跳过片尾',
                    seconds: settings.defaultSkipOutroSec,
                    onChanged: (v) =>
                        _update((s) => s.copyWith(defaultSkipOutroSec: v)),
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('默认开启弹幕叠加'),
                    value: settings.danmakuEnabled,
                    onChanged: (v) =>
                        _update((s) => s.copyWith(danmakuEnabled: v)),
                  ),
                  if (settings.danmakuEnabled) ...[
                    Row(
                      children: [
                        const Text('弹幕透明度'),
                        Expanded(
                          child: Slider(
                            value: settings.danmakuOpacity.clamp(0.2, 1.0),
                            min: 0.2,
                            max: 1.0,
                            divisions: 8,
                            onChanged: (v) =>
                                _update((s) => s.copyWith(danmakuOpacity: v)),
                          ),
                        ),
                        Text('${(settings.danmakuOpacity * 100).round()}%'),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('弹幕默认字号'),
                        Expanded(
                          child: Slider(
                            value: settings.danmakuFontSize.clamp(12.0, 28.0),
                            min: 12,
                            max: 28,
                            divisions: 8,
                            onChanged: (v) =>
                                _update((s) => s.copyWith(danmakuFontSize: v)),
                          ),
                        ),
                        Text('${settings.danmakuFontSize.round()} px'),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 3. 离线缓存设置
          const _SettingsGroupTitle(
            title: '离线下载与并发',
            icon: Icons.download_for_offline_outlined,
          ),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('同时下载线程/并发数'),
                      const Spacer(),
                      Text(
                        '${settings.maxConcurrentDownloads} 个任务',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.maxConcurrentDownloads.toDouble().clamp(1, 8),
                    min: 1,
                    max: 8,
                    divisions: 7,
                    onChanged: (v) {
                      final count = v.round();
                      _update((s) => s.copyWith(maxConcurrentDownloads: count));
                      ref
                          .read(downloadServiceProvider)
                          .updateMaxConcurrent(count);
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 4. GitHub 分发与镜像加速
          Row(
            children: [
              const Expanded(
                child: _SettingsGroupTitle(
                  title: 'GitHub 镜像加速节点',
                  icon: Icons.speed_rounded,
                ),
              ),
              TextButton.icon(
                onPressed: () => _showAddMirrorDialog(settings),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('新增镜像'),
              ),
              FilledButton.tonalIcon(
                onPressed:
                    _probingAll ? null : () => _probeAllMirrors(settings),
                icon: _probingAll
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check_rounded, size: 17),
                label: const Text('一键测速'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Column(
              children: [
                _MirrorTile(
                  label: '直连 GitHub 官方（无代理）',
                  prefix: '',
                  selected: settings.githubMirrorPrefix.isEmpty,
                  probing: _probingMirrors.contains(''),
                  hasProbed: _mirrorLatencies.containsKey(''),
                  latencyMs: _mirrorLatencies[''],
                  onSelect: () =>
                      _update((s) => s.copyWith(githubMirrorPrefix: '')),
                ),
                ...settings.customMirrors.map((mirror) {
                  return _MirrorTile(
                    label: mirror,
                    prefix: mirror,
                    selected: settings.githubMirrorPrefix == mirror,
                    probing: _probingMirrors.contains(mirror),
                    hasProbed: _mirrorLatencies.containsKey(mirror),
                    latencyMs: _mirrorLatencies[mirror],
                    onSelect: () =>
                        _update((s) => s.copyWith(githubMirrorPrefix: mirror)),
                    onDelete: () {
                      final nextList = List<String>.from(settings.customMirrors)
                        ..remove(mirror);
                      final nextSelected =
                          settings.githubMirrorPrefix == mirror
                              ? ''
                              : settings.githubMirrorPrefix;
                      _update(
                        (s) => s.copyWith(
                          customMirrors: nextList,
                          githubMirrorPrefix: nextSelected,
                        ),
                      );
                    },
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 5. 存储与全量本地备份恢复
          const _SettingsGroupTitle(
            title: '存储清理与全量备份',
            icon: Icons.backup_outlined,
          ),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('清理图片与本地代理缓存'),
                  subtitle: const Text('释放缩略图内存与反代解密临时碎片文件'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _clearCaches,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.save_alt_rounded),
                  title: const Text('导出全量 JSON 备份到本地文件'),
                  subtitle: const Text('包含订阅仓库、已安装源、观看历史、收藏与全部设置'),
                  trailing: _backingUp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _backingUp
                      ? null
                      : () => _exportBackup(settings, share: false),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.share_rounded),
                  title: const Text('通过系统分享导出全量备份'),
                  subtitle: const Text('跨设备迁移或微信/文件助手发送'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _backingUp
                      ? null
                      : () => _exportBackup(settings, share: true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('从 JSON 备份文件恢复数据'),
                  subtitle: const Text('导入之前导出的 .json 备份文件'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _importBackup,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 6. 开源检查更新与关于
          const _SettingsGroupTitle(
            title: '开源版本更新与声明',
            icon: Icons.info_outline_rounded,
          ),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.system_update_rounded),
                  title: const Text('检查 GitHub 最新开源版本'),
                  subtitle: Text(
                    settings.githubReleaseRepo.isEmpty
                        ? '未指定仓库，点击填写 owner/repo 检查更新'
                        : '目标仓库：${settings.githubReleaseRepo}',
                  ),
                  trailing: _checkingUpdate
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _checkingUpdate
                      ? null
                      : () => _editReleaseRepoAndCheck(settings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: Text('猿视频（YuanSP）$versionLabel'),
                  subtitle: const Text(
                    'MIT 纯净开源 · 零广告 · 零埋点 · 无云控\n所有内容由用户自主添加或订阅的公开 YSP-v2 源驱动',
                  ),
                  isThreeLine: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupTitle extends StatelessWidget {
  const _SettingsGroupTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DefaultSkipRow extends StatelessWidget {
  const _DefaultSkipRow({
    required this.label,
    required this.seconds,
    required this.onChanged,
  });

  final String label;
  final int seconds;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Text(
                  seconds == 0 ? '关闭' : '$seconds 秒',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ],
            ),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: seconds >= 10
                ? () => onChanged(seconds - 10)
                : (seconds > 0 ? () => onChanged(0) : null),
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
          const SizedBox(width: 4),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: seconds <= 290 ? () => onChanged(seconds + 10) : null,
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _MirrorTile extends StatelessWidget {
  const _MirrorTile({
    required this.label,
    required this.prefix,
    required this.selected,
    required this.probing,
    required this.hasProbed,
    required this.latencyMs,
    required this.onSelect,
    this.onDelete,
  });

  final String label;
  final String prefix;
  final bool selected;
  final bool probing;
  final bool hasProbed;
  final int? latencyMs;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget? trailingBadge;
    if (probing) {
      trailingBadge = const SizedBox(
        width: 15,
        height: 15,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (hasProbed) {
      final ok = latencyMs != null;
      final color = !ok
          ? Colors.red
          : (latencyMs! < 600 ? Colors.green : Colors.orange);
      trailingBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          ok ? '${latencyMs}ms' : '超时',
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return ListTile(
      leading: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded,
        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?trailingBadge,
          if (onDelete != null)
            IconButton(
              tooltip: '移除镜像',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
      onTap: onSelect,
    );
  }
}
