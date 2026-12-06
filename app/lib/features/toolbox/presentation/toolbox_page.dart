import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../shared/widgets/media_cover_image.dart';

/// 离线任务过滤条件。
enum _DownloadFilter {
  all('全部'),
  active('下载中'),
  completed('已完成'),
  paused('已暂停');

  const _DownloadFilter(this.label);
  final String label;
}

/// 二级专注「下载管理」页面：统一亮暗主题设计，支持加密封面显示、批量启停及点击已缓存任务直入沉浸短视频播放。
class ToolboxPage extends ConsumerStatefulWidget {
  const ToolboxPage({super.key});

  @override
  ConsumerState<ToolboxPage> createState() => _ToolboxPageState();
}

class _ToolboxPageState extends ConsumerState<ToolboxPage> {
  _DownloadFilter _filter = _DownloadFilter.all;
  StorageUsageInfo? _usageInfo;

  @override
  void initState() {
    super.initState();
    _refreshStorageUsage();
  }

  Future<void> _refreshStorageUsage() async {
    try {
      final info = await ref.read(downloadServiceProvider).getStorageUsage();
      if (mounted) setState(() => _usageInfo = info);
    } catch (_) {}
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var val = bytes.toDouble();
    var idx = 0;
    while (val >= 1024 && idx < units.length - 1) {
      val /= 1024;
      idx++;
    }
    return '${val.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
  }

  void _playCompletedQueue(
    List<DownloadTaskRecord> allTasks,
    DownloadTaskRecord clickedTask,
  ) {
    final completed = allTasks
        .where(
          (t) =>
              t.status == DownloadStatus.completed &&
              t.localPath != null &&
              t.localPath!.trim().isNotEmpty,
        )
        .toList();
    if (completed.isEmpty) return;

    final initialIndex = completed.indexWhere(
      (t) => t.taskId == clickedTask.taskId,
    );
    final items = completed.map((t) {
      final localPath = t.localPath!.trim();
      final isHls = localPath.toLowerCase().endsWith('.m3u8') ||
          localPath.toLowerCase().endsWith('.m3u');
      final titleText = t.episodeTitle.trim().isNotEmpty &&
              t.episodeTitle.trim() != '正片'
          ? '${t.title} · ${t.episodeTitle}'
          : t.title;
      return MediaItem(
        id: t.videoId,
        sourceId: t.sourceId,
        title: titleText,
        cover: MediaCoverImage.decodeFlexible(t.coverUrl),
        playStream: PlayableStream(
          url: localPath,
          format: isHls ? StreamFormat.hls : StreamFormat.auto,
        ),
        isShortVideo: true,
      );
    }).toList();

    context.push(
      AppRoutePaths.shortFeed,
      extra: ShortFeedRouteArgs(
        items: items,
        initialIndex: initialIndex >= 0 ? initialIndex : 0,
        isLocalFeed: true,
      ),
    );
  }

  Future<void> _confirmDeleteTask(
    OfflineDownloadService downloader,
    DownloadTaskRecord task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除下载任务'),
        content: Text('确定删除「${task.title}」并清理已缓存在本地的视频分片文件吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await downloader.delete(task.taskId, deleteFiles: true);
      await _refreshStorageUsage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final downloader = ref.watch(downloadServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('下载管理'),
        actions: [
          StreamBuilder<List<DownloadTaskRecord>>(
            stream: downloader.tasksStream,
            initialData: downloader.currentTasks,
            builder: (context, snapshot) {
              final tasks = snapshot.data ?? const <DownloadTaskRecord>[];
              if (tasks.isEmpty) return const SizedBox.shrink();
              final hasPausedOrFailed = tasks.any(
                (t) =>
                    t.status == DownloadStatus.paused ||
                    t.status == DownloadStatus.failed,
              );
              final hasActive = tasks.any(
                (t) =>
                    t.status == DownloadStatus.downloading ||
                    t.status == DownloadStatus.queued,
              );
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPausedOrFailed)
                    IconButton(
                      tooltip: '全部开始',
                      onPressed: () async {
                        await downloader.resumeAll();
                        await _refreshStorageUsage();
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                  if (hasActive)
                    IconButton(
                      tooltip: '全部暂停',
                      onPressed: () async {
                        await downloader.pauseAll();
                        await _refreshStorageUsage();
                      },
                      icon: const Icon(Icons.pause_rounded),
                    ),
                  const SizedBox(width: 4),
                ],
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<DownloadTaskRecord>>(
        stream: downloader.tasksStream,
        initialData: downloader.currentTasks,
        builder: (context, snapshot) {
          final allTasks = snapshot.data ?? const <DownloadTaskRecord>[];
          final filtered = allTasks.where((t) {
            return switch (_filter) {
              _DownloadFilter.all => true,
              _DownloadFilter.active =>
                t.status == DownloadStatus.downloading ||
                    t.status == DownloadStatus.queued,
              _DownloadFilter.completed =>
                t.status == DownloadStatus.completed,
              _DownloadFilter.paused =>
                t.status == DownloadStatus.paused ||
                    t.status == DownloadStatus.failed,
            };
          }).toList();

          final activeCount = allTasks
              .where(
                (t) =>
                    t.status == DownloadStatus.downloading ||
                    t.status == DownloadStatus.queued,
              )
              .length;
          final completedCount = allTasks
              .where((t) => t.status == DownloadStatus.completed)
              .length;

          return CustomScrollView(
            slivers: [
              // 存储概览轻卡
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.cardBorder, width: 0.75),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colors.mutedSurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.folder_zip_outlined,
                            size: 20,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '共 ${allTasks.length} 个任务 · 已占用 ${_formatBytes(_usageInfo?.usedBytes ?? 0)}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$activeCount 个正在缓存 · $completedCount 个已缓存可离线观看',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.subtleText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 状态筛选胶囊条
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: _DownloadFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final f = _DownloadFilter.values[idx];
                      final selected = _filter == f;
                      return GestureDetector(
                        onTap: () => setState(() => _filter = f),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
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
                            f.label,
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

              if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: colors.mutedSurface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              Icons.download_for_offline_outlined,
                              size: 30,
                              color: colors.subtleText,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            allTasks.isEmpty ? '暂无离线下载任务' : '当前筛选下没有任务',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            allTasks.isEmpty
                                ? '在视频播放页点击右下角菜单中的「下载视频」即可高速离线缓存。'
                                : '切换上方状态胶囊可查看全部下载任务。',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final task = filtered[i];
                      return _DownloadTaskCard(
                        task: task,
                        formatBytes: _formatBytes,
                        onPause: () async {
                          await downloader.pause(task.taskId);
                          await _refreshStorageUsage();
                        },
                        onResume: () async {
                          await downloader.resume(task.taskId);
                          await _refreshStorageUsage();
                        },
                        onRetry: () async {
                          await downloader.retry(task.taskId);
                          await _refreshStorageUsage();
                        },
                        onDelete: () => _confirmDeleteTask(downloader, task),
                        onOpenPlay: task.status == DownloadStatus.completed &&
                                task.localPath != null &&
                                task.localPath!.trim().isNotEmpty
                            ? () => _playCompletedQueue(allTasks, task)
                            : null,
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DownloadTaskCard extends StatelessWidget {
  const _DownloadTaskCard({
    required this.task,
    required this.formatBytes,
    required this.onPause,
    required this.onResume,
    required this.onRetry,
    required this.onDelete,
    this.onOpenPlay,
  });

  final DownloadTaskRecord task;
  final String Function(int) formatBytes;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onRetry;
  final VoidCallback onDelete;
  final VoidCallback? onOpenPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final pct = (task.progress.clamp(0.0, 1.0) * 100).toStringAsFixed(0);

    final (statusLabel, statusColor) = switch (task.status) {
      DownloadStatus.queued => ('排队中', colors.subtleText),
      DownloadStatus.downloading => ('下载中', theme.colorScheme.primary),
      DownloadStatus.paused => ('已暂停', Colors.orange),
      DownloadStatus.completed => ('已缓存', const Color(0xFF22C55E)),
      DownloadStatus.failed => ('下载失败', colors.accentRed),
    };

    final segText = task.totalSegments > 0
        ? '${task.completedSegments}/${task.totalSegments} 分片'
        : formatBytes(task.downloadedBytes);
    final coverResource = MediaCoverImage.decodeFlexible(task.coverUrl);

    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.cardBorder, width: 0.75),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenPlay,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              MediaCoverImage(
                resource: coverResource,
                url: coverResource == null ? task.coverUrl : null,
                width: 60,
                height: 80,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (task.episodeTitle.trim().isNotEmpty &&
                        task.episodeTitle.trim() != '正片') ...[
                      const SizedBox(height: 3),
                      Text(
                        task.episodeTitle.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.subtleText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (task.status == DownloadStatus.completed)
                      Row(
                        children: [
                          const Icon(
                            Icons.offline_pin_rounded,
                            size: 14,
                            color: Color(0xFF22C55E),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '已缓存${task.downloadedBytes > 0 ? " · ${formatBytes(task.downloadedBytes)}" : ""} · 点击直接播放',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.subtleText,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: task.progress.clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: colors.mutedSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '$pct% · $segText${task.totalBytes > 0 ? " / ${formatBytes(task.totalBytes)}" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.subtleText,
                        ),
                      ),
                    ],
                    if (task.errorMessage != null &&
                        task.errorMessage!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          task.errorMessage!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.accentRed,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (task.status == DownloadStatus.downloading ||
                  task.status == DownloadStatus.queued)
                IconButton(
                  tooltip: '暂停',
                  onPressed: onPause,
                  icon: const Icon(Icons.pause_circle_outline_rounded),
                )
              else if (task.status == DownloadStatus.paused)
                IconButton(
                  tooltip: '继续下载',
                  onPressed: onResume,
                  icon: const Icon(Icons.play_circle_outline_rounded),
                )
              else if (task.status == DownloadStatus.failed)
                IconButton(
                  tooltip: '重试',
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                )
              else
                IconButton(
                  tooltip: '立即播放',
                  onPressed: onOpenPlay,
                  icon: Icon(
                    Icons.play_circle_filled_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
              IconButton(
                tooltip: '删除任务',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.subtleText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
