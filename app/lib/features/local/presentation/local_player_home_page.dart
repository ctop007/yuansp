import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/storage/device_storage_service.dart';

/// 本地视频主屏：极简设计，以设备本地视频与短视频上下滑沉浸播放为核心入口。
class LocalPlayerHomePage extends ConsumerStatefulWidget {
  const LocalPlayerHomePage({super.key});

  @override
  ConsumerState<LocalPlayerHomePage> createState() =>
      _LocalPlayerHomePageState();
}

class _LocalPlayerHomePageState extends ConsumerState<LocalPlayerHomePage>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _permissionDenied = false;
  bool _isGridMode = true;
  String _selectedFolder = '全部';
  List<DeviceVideoItem> _videos = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanLocalVideos();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 从系统权限设置页返回时自动重扫，提升无感体验
    if (state == AppLifecycleState.resumed && _permissionDenied) {
      _scanLocalVideos();
    }
  }

  Future<void> _scanLocalVideos() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    final storage = ref.read(deviceStorageServiceProvider);
    final res = await storage.scanDeviceVideos();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _permissionDenied = res.permissionDenied;
      _videos = res.items;
    });
  }

  Future<void> _requestPermissionAndScan() async {
    final storage = ref.read(deviceStorageServiceProvider);
    final granted = await storage.requestVideoPermission();
    if (!mounted) return;
    if (granted) {
      await _scanLocalVideos();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未授予视频读取权限，您也可以手动挑选视频文件播放')),
      );
    }
  }

  Future<void> _pickManualVideos() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '挑选本地视频文件',
        type: FileType.video,
      );
      if (files.isEmpty) return;

      final paths = files
          .map((f) => f.path)
          .whereType<String>()
          .where((e) => e.isNotEmpty)
          .toList();
      if (paths.isEmpty) return;

      final storage = ref.read(deviceStorageServiceProvider);
      final added = await storage.addManualVideoFiles(paths);
      await _scanLocalVideos();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added > 0 ? '已添加 $added 个本地视频' : '所选视频已在列表中'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('选择视频失败：$e')),
      );
    }
  }

  List<String> get _folderOptions {
    final set = <String>{};
    for (final v in _videos) {
      if (v.folderName.trim().isNotEmpty) {
        set.add(v.folderName.trim());
      }
    }
    final sorted = set.toList()..sort();
    return ['全部', ...sorted];
  }

  void _openInShortPlayer(
    List<DeviceVideoItem> list,
    int index, {
    int initialPositionMs = 0,
  }) {
    if (list.isEmpty) return;
    context.push(
      AppRoutePaths.shortFeed,
      extra: ShortFeedRouteArgs(
        items: list.map((e) => e.toMediaItem()).toList(),
        initialIndex: index.clamp(0, list.length - 1),
        isLocalFeed: true,
        initialPositionMs: initialPositionMs,
      ),
    );
  }

  void _resumeLastLocalHistory(WatchHistory latest) {
    final idx = _videos.indexWhere(
      (v) => v.path == latest.videoId || v.id == latest.videoId,
    );
    if (idx >= 0) {
      _openInShortPlayer(
        _videos,
        idx,
        initialPositionMs: latest.positionMs,
      );
      return;
    }
    // 若列表尚未扫描到该文件，尝试直接以单条记录唤醒播放
    final directPath = latest.episodeId.isNotEmpty
        ? latest.episodeId
        : latest.videoId;
    if (!kIsWeb && File(directPath).existsSync()) {
      context.push(
        AppRoutePaths.shortFeed,
        extra: ShortFeedRouteArgs(
          items: [
            MediaItem(
              id: latest.videoId,
              sourceId: 'local.device',
              title: latest.title,
              cover: MediaResource(url: directPath),
              playStream: PlayableStream(url: directPath),
              isShortVideo: true,
            ),
          ],
          initialIndex: 0,
          isLocalFeed: true,
          initialPositionMs: latest.positionMs,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('原视频文件已移动或删除')),
      );
    }
  }

  Future<void> _confirmRemoveManual(DeviceVideoItem item) async {
    if (!item.isUserAdded) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移出列表'),
        content: Text('仅将「${item.title}」从当前播放列表中移除，不会删除设备原始文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(deviceStorageServiceProvider).removeManualVideoFile(item.path);
      await _scanLocalVideos();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final histories = ref.watch(watchHistoriesProvider).value ?? const [];
    WatchHistory? latestLocal;
    for (final h in histories) {
      if (h.sourceId == 'local.device') {
        latestLocal = h;
        break;
      }
    }

    final folders = _folderOptions;
    final activeFolder = folders.contains(_selectedFolder)
        ? _selectedFolder
        : '全部';
    final displayed = activeFolder == '全部'
        ? _videos
        : _videos.where((v) => v.folderName == activeFolder).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _scanLocalVideos,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 顶部极简标题栏
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '本地视频',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _videos.isEmpty
                                  ? '纯本地极简短视频播放器'
                                  : '共 ${_videos.length} 个本地视频 · 点击沉浸连刷',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.subtleText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_videos.isNotEmpty)
                        _HeaderIconButton(
                          tooltip: _isGridMode ? '切换列表视图' : '切换网格视图',
                          icon: _isGridMode
                              ? Icons.view_agenda_outlined
                              : Icons.grid_view_rounded,
                          onTap: () =>
                              setState(() => _isGridMode = !_isGridMode),
                        ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        tooltip: '挑选本地视频文件',
                        icon: Icons.add_rounded,
                        onTap: _pickManualVideos,
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        tooltip: '重新扫描设备视频',
                        icon: Icons.refresh_rounded,
                        onTap: _scanLocalVideos,
                      ),
                    ],
                  ),
                ),
              ),

              // 最近一次本地观看续播轻条
              if (latestLocal != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                    child: _ContinueWatchingPill(
                      record: latestLocal,
                      onTap: () => _resumeLastLocalHistory(latestLocal!),
                    ),
                  ),
                ),

              // 文件夹筛选胶囊条
              if (folders.length > 2)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: folders.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (ctx, idx) {
                        final folder = folders[idx];
                        final selected = folder == activeFolder;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedFolder = folder),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : colors.mutedSurface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              folder,
                              style: TextStyle(
                                color: selected
                                    ? theme.colorScheme.onPrimary
                                    : colors.subtleText,
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

              // 加载中 / 空态 / 权限缺失 / 视频列表
              if (_loading && _videos.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                )
              else if (displayed.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _LocalEmptyState(
                    permissionDenied: _permissionDenied,
                    onRequestPermission: _requestPermissionAndScan,
                    onPickFiles: _pickManualVideos,
                    onGoSources: () => context.go(AppRoutePaths.sources),
                  ),
                )
              else if (_isGridMode)
                SliverLayoutBuilder(
                  builder: (ctx, constraints) {
                    final w = constraints.crossAxisExtent;
                    final cols = w >= 1000
                        ? 5
                        : (w >= 700 ? 4 : (w >= 480 ? 3 : 2));
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                      sliver: SliverGrid(
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.64,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (ctx, idx) {
                            final item = displayed[idx];
                            return _LocalVideoPosterCard(
                              item: item,
                              colorIndex: idx,
                              onTap: () => _openInShortPlayer(displayed, idx),
                              onLongPress: item.isUserAdded
                                  ? () => _confirmRemoveManual(item)
                                  : null,
                            );
                          },
                          childCount: displayed.length,
                        ),
                      ),
                    );
                  },
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  sliver: SliverList.separated(
                    itemCount: displayed.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      final item = displayed[idx];
                      return _LocalVideoListTile(
                        item: item,
                        onTap: () => _openInShortPlayer(displayed, idx),
                        onLongPress: item.isUserAdded
                            ? () => _confirmRemoveManual(item)
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.mutedSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}

class _ContinueWatchingPill extends StatelessWidget {
  const _ContinueWatchingPill({required this.record, required this.onTap});

  final WatchHistory record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final posDur = Duration(milliseconds: record.positionMs);
    final min = posDur.inMinutes.toString().padLeft(2, '0');
    final sec = (posDur.inSeconds % 60).toString().padLeft(2, '0');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.cardBorder, width: 0.75),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                color: theme.colorScheme.onPrimary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '继续观看 · ${record.positionMs > 0 ? "$min:$sec" : "上次播放"}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    record.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.subtleText,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _LocalVideoPosterCard extends StatelessWidget {
  const _LocalVideoPosterCard({
    required this.item,
    required this.colorIndex,
    required this.onTap,
    this.onLongPress,
  });

  final DeviceVideoItem item;
  final int colorIndex;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  static const List<List<Color>> _cardGradients = [
    [Color(0xFF1A1D26), Color(0xFF0E1016)],
    [Color(0xFF1D1B29), Color(0xFF100F18)],
    [Color(0xFF162028), Color(0xFF0B1218)],
    [Color(0xFF231B22), Color(0xFF130E13)],
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final palette = _cardGradients[colorIndex % _cardGradients.length];
    final ext = p
        .extension(item.path)
        .replaceFirst('.', '')
        .toUpperCase();
    final quality = _qualityTag(item);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.75,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.thumbnailPath != null &&
                      item.thumbnailPath!.isNotEmpty &&
                      File(item.thumbnailPath!).existsSync()) ...[
                    Image.file(
                      File(item.thumbnailPath!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    // 上下轻柔暗角遮罩，确保角标与播放钮在明亮缩略图上同样清晰
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x52000000),
                            Color(0x00000000),
                            Color(0x88000000),
                          ],
                        ),
                      ),
                    ),
                  ],
                  // 极简居中的毛玻璃播放圆形按钮
                  Center(
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                          width: 0.75,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                  // 左上角格式 / 画质角标
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Row(
                      children: [
                        if (ext.isNotEmpty)
                          _CardGlassChip(label: ext),
                        if (quality != null) ...[
                          const SizedBox(width: 4),
                          _CardGlassChip(label: quality),
                        ],
                      ],
                    ),
                  ),
                  // 右下角时长与文件大小角标
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Row(
                      children: [
                        Text(
                          _formatBytes(item.sizeBytes),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        if (item.durationMs > 0)
                          _CardGlassChip(
                            label: _formatDuration(item.durationMs),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _cleanTitle(item.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.folderName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.subtleText,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalVideoListTile extends StatelessWidget {
  const _LocalVideoListTile({
    required this.item,
    required this.onTap,
    this.onLongPress,
  });

  final DeviceVideoItem item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final ext = p.extension(item.path).replaceFirst('.', '').toUpperCase();

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.cardBorder, width: 0.75),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFF14161D),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.thumbnailPath != null &&
                      item.thumbnailPath!.isNotEmpty &&
                      File(item.thumbnailPath!).existsSync())
                    Image.file(
                      File(item.thumbnailPath!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  Container(
                    color: Colors.black.withValues(alpha: 0.22),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _cleanTitle(item.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.folderName} · ${ext.isEmpty ? "VIDEO" : ext} · ${_formatBytes(item.sizeBytes)}${item.durationMs > 0 ? " · ${_formatDuration(item.durationMs)}" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.subtleText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.subtleText,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _CardGlassChip extends StatelessWidget {
  const _CardGlassChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LocalEmptyState extends StatelessWidget {
  const _LocalEmptyState({
    required this.permissionDenied,
    required this.onRequestPermission,
    required this.onPickFiles,
    required this.onGoSources,
  });

  final bool permissionDenied;
  final VoidCallback onRequestPermission;
  final VoidCallback onPickFiles;
  final VoidCallback onGoSources;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: colors.mutedSurface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  permissionDenied
                      ? Icons.folder_open_rounded
                      : Icons.video_library_outlined,
                  size: 32,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                permissionDenied ? '授权读取设备视频' : '设备暂无本地视频',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                permissionDenied
                    ? '开启本地媒体访问权限后，即可用短视频沉浸手势流畅刷看设备里的全部视频。'
                    : '你可以挑选手机相册或文件夹里的视频文件，也可以在「源」中扫描导入下载目录下的扩展解析源。',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.subtleText,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              if (permissionDenied) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onRequestPermission,
                    child: const Text('一键授权并扫描视频'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: permissionDenied
                    ? OutlinedButton(
                        onPressed: onPickFiles,
                        child: const Text('手动挑选视频文件'),
                      )
                    : FilledButton.icon(
                        onPressed: onPickFiles,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('添加本地视频文件'),
                      ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onGoSources,
                child: Text(
                  '前往扫描本地扩展源 →',
                  style: TextStyle(color: colors.subtleText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _cleanTitle(String raw) {
  final dot = raw.lastIndexOf('.');
  if (dot <= 0) return raw;
  return raw.substring(0, dot);
}

String? _qualityTag(DeviceVideoItem item) {
  final maxDim = item.width > item.height ? item.width : item.height;
  if (maxDim >= 2160) return '4K';
  if (maxDim >= 1080) return '1080P';
  if (item.height > item.width && item.height > 0) return '竖屏';
  return null;
}

String _formatDuration(int ms) {
  final totalSec = (ms / 1000).round();
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '本地';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
