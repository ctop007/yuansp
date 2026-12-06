import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/backup/backup_restore_service.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';

/// 极简“我的”空间：亮暗主题实时切换、历史/收藏/离线缓存统计及纯本地备份设置。
class MinePage extends ConsumerStatefulWidget {
  const MinePage({super.key});

  @override
  ConsumerState<MinePage> createState() => _MinePageState();
}

class _MinePageState extends ConsumerState<MinePage> {
  String _versionLabel = 'v2.0.0';
  bool _backingUp = false;

  @override
  void initState() {
    super.initState();
    _loadPackageVersion();
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted && info.version.isNotEmpty) {
        setState(() => _versionLabel = 'v${info.version}');
      }
    } catch (_) {}
  }

  Future<void> _update(AppSettings Function(AppSettings s) updater) async {
    await ref.read(appSettingsProvider.notifier).updateSettings(updater);
  }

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
          SnackBar(content: Text('清理失败：$e')),
        );
      }
    }
  }

  BackupRestoreService _createBackupService() {
    return BackupRestoreService(
      database: ref.read(appDatabaseProvider),
      settingsNotifier: ref.read(appSettingsProvider.notifier),
      readSettings: () => ref.read(appSettingsProvider).value,
      appVersion: _versionLabel.replaceFirst('v', ''),
    );
  }

  Future<void> _exportBackup(AppSettings settings) async {
    setState(() => _backingUp = true);
    try {
      final jsonStr =
          await _createBackupService().exportToJsonString(settings: settings);
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final saved = await FilePicker.saveFile(
        dialogTitle: '保存本地全量备份文件',
        fileName: 'yuansp_backup_$stamp.ysp-backup.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('本地配置与源备份已保存')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _importBackup() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '选择备份 JSON 文件',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final raw = utf8.decode(bytes, allowMalformed: true);
      final report = await _createBackupService().restoreFromJsonString(
        raw,
        mode: BackupRestoreMode.merge,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '恢复完成：源 ${report.sourcesCount} 个，收藏 ${report.favoritesCount} 条',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('恢复备份失败：$e')),
      );
    }
  }

  Future<void> _openDirectUrlDialog() async {
    final urlCtrl = TextEditingController();
    final titleCtrl = TextEditingController(text: '本地 / 网络直链播放');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('流媒体直链播放'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: '标题（可选）',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: urlCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '流媒体地址（MP4 / M3U8）',
                hintText: 'https://...',
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final url = urlCtrl.text.trim();
              if (url.isEmpty) return;
              Navigator.pop(ctx);
              context.push(
                AppRoutePaths.directPlay,
                extra: DirectPlayRouteArgs(
                  title: titleCtrl.text.trim().isEmpty
                      ? '直链播放'
                      : titleCtrl.text.trim(),
                  stream: PlayableStream(url: url),
                ),
              );
            },
            child: const Text('立即播放'),
          ),
        ],
      ),
    );
    urlCtrl.dispose();
    titleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final settings =
        ref.watch(appSettingsProvider).value ?? const AppSettings();
    final histories = ref.watch(watchHistoriesProvider).value ?? const [];
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final downloadCount = ref.watch(downloadServiceProvider).currentTasks.length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
          children: [
            // 顶部极简标题
            Text(
              '我的',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 16),

            // 亮暗外观三段切换卡
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.cardBorder, width: 0.75),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.contrast_rounded, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '外观主题',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        AppTheme.themeModeLabel(settings.themeMode),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.subtleText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colors.mutedSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _ThemeSegmentOption(
                          label: '跟随系统',
                          icon: Icons.brightness_auto_rounded,
                          selected: settings.themeMode == ThemeMode.system,
                          onTap: () => _update(
                            (s) => s.copyWith(themeMode: ThemeMode.system),
                          ),
                        ),
                        _ThemeSegmentOption(
                          label: '浅色',
                          icon: Icons.light_mode_rounded,
                          selected: settings.themeMode == ThemeMode.light,
                          onTap: () => _update(
                            (s) => s.copyWith(themeMode: ThemeMode.light),
                          ),
                        ),
                        _ThemeSegmentOption(
                          label: '深色',
                          icon: Icons.dark_mode_rounded,
                          selected: settings.themeMode == ThemeMode.dark,
                          onTap: () => _update(
                            (s) => s.copyWith(themeMode: ThemeMode.dark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 观看历史 / 我的收藏 / 离线缓存 三宫格统计入口
            Row(
              children: [
                Expanded(
                  child: _StatEntryCard(
                    icon: Icons.history_rounded,
                    label: '观看历史',
                    count: histories.length,
                    onTap: () => context.push('${AppRoutePaths.library}?tab=1'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatEntryCard(
                    icon: Icons.favorite_border_rounded,
                    label: '我的收藏',
                    count: favorites.length,
                    onTap: () => context.push('${AppRoutePaths.library}?tab=0'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatEntryCard(
                    icon: Icons.download_done_rounded,
                    label: '离线缓存',
                    count: downloadCount,
                    onTap: () => context.push(AppRoutePaths.downloads),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 播放与手势体验分组
            const _SectionLabel(label: '播放体验'),
            const SizedBox(height: 8),
            _GroupedCard(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('短视频默认铺满画面'),
                  subtitle: const Text('开启后自动裁切黑边以全屏铺满播放'),
                  value: settings.preferShortCoverFit,
                  onChanged: (v) => _update(
                    (s) => s.copyWith(preferShortCoverFit: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile.adaptive(
                  title: const Text('多集短剧播完自动连播下一集'),
                  value: settings.autoPlayNext,
                  onChanged: (v) => _update(
                    (s) => s.copyWith(autoPlayNext: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: const Text(
                    '长按快进倍速',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: SegmentedButton<double>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    segments: const [
                      ButtonSegment(value: 1.5, label: Text('1.5x')),
                      ButtonSegment(value: 2.0, label: Text('2.0x')),
                      ButtonSegment(value: 3.0, label: Text('3.0x')),
                    ],
                    selected: {
                      [1.5, 2.0, 3.0].contains(settings.longPressSpeed)
                          ? settings.longPressSpeed
                          : 2.0,
                    },
                    onSelectionChanged: (val) => _update(
                      (s) => s.copyWith(longPressSpeed: val.first),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // 本地工具与数据备份
            const _SectionLabel(label: '工具与数据'),
            const SizedBox(height: 8),
            _GroupedCard(
              children: [
                ListTile(
                  leading: const Icon(Icons.link_rounded),
                  title: const Text('流媒体直链播放'),
                  subtitle: const Text('临时打开一条 MP4 / M3U8 地址'),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: _openDirectUrlDialog,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.terminal_rounded),
                  title: const Text('源运行调试日志'),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push(AppRoutePaths.sourceLogs),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('导出本地备份'),
                  subtitle: const Text('生成 .ysp-backup.json 备份文件'),
                  trailing: _backingUp
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: _backingUp ? null : () => _exportBackup(settings),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('从本地备份文件恢复'),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: _importBackup,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('清理图片与本地代理缓存'),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: _clearCaches,
                ),
              ],
            ),

            const SizedBox(height: 20),

            // 极简关于卡
            Center(
              child: Text(
                '猿视频 YuanSP $_versionLabel · 纯本地视频播放器与离线自选源框架',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.subtleText,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSegmentOption extends StatelessWidget {
  const _ThemeSegmentOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.surfaceContainerLowest
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: theme.colorScheme.shadow,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? theme.colorScheme.onSurface
                    : colors.subtleText,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? theme.colorScheme.onSurface
                      : colors.subtleText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatEntryCard extends StatelessWidget {
  const _StatEntryCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.cardBorder, width: 0.75),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.onSurface),
                const Spacer(),
                Text(
                  '$count',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.subtleText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: colors.subtleText,
        ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.cardBorder, width: 0.75),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
