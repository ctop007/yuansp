import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';

/// 离线任务过滤条件。
enum _DownloadFilter {
  all('全部'),
  active('进行中'),
  completed('已完成'),
  failed('失败');

  const _DownloadFilter(this.label);
  final String label;
}

/// 视频工具箱与离线缓存管理中心页面。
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

  /// 弹出直链与自定义 Header 输入起播表单。
  Future<void> _openDirectUrlDialog() async {
    final titleCtrl = TextEditingController(text: '网络直链播放');
    final urlCtrl = TextEditingController();
    final headerRows = <MapEntry<TextEditingController, TextEditingController>>[
      MapEntry(
        TextEditingController(text: 'Referer'),
        TextEditingController(),
      ),
      MapEntry(
        TextEditingController(text: 'User-Agent'),
        TextEditingController(),
      ),
    ];
    var format = StreamFormat.auto;
    String? urlError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('直链与自定义 Header 起播'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: '展示标题（可选）',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: '媒体直链 URL',
                      hintText: 'https://example.com/live/stream.m3u8',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      errorText: urlError,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<StreamFormat>(
                    initialValue: format,
                    decoration: const InputDecoration(
                      labelText: '流格式提示',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: StreamFormat.values
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(f.name.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => format = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text(
                        '自定义 HTTP 请求头',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          setDialogState(() {
                            headerRows.add(
                              MapEntry(
                                TextEditingController(),
                                TextEditingController(),
                              ),
                            );
                          });
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('新增行'),
                      ),
                    ],
                  ),
                  ...List.generate(headerRows.length, (i) {
                    final pair = headerRows[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: pair.key,
                              decoration: const InputDecoration(
                                hintText: 'Header 键',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: pair.value,
                              decoration: const InputDecoration(
                                hintText: 'Header 值',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              setDialogState(() {
                                final removed = headerRows.removeAt(i);
                                removed.key.dispose();
                                removed.value.dispose();
                              });
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton.icon(
              onPressed: () {
                final url = urlCtrl.text.trim();
                if (url.isEmpty) {
                  setDialogState(() => urlError = '请输入有效流媒体地址');
                  return;
                }
                final headers = <String, String>{};
                for (final row in headerRows) {
                  final k = row.key.text.trim();
                  final v = row.value.text.trim();
                  if (k.isNotEmpty && v.isNotEmpty) {
                    headers[k] = v;
                  }
                }
                final title = titleCtrl.text.trim().isEmpty
                    ? '直链播放'
                    : titleCtrl.text.trim();
                Navigator.of(ctx).pop();
                context.push(
                  AppRoutePaths.directPlay,
                  extra: DirectPlayRouteArgs(
                    title: title,
                    subtitle: format.name.toUpperCase(),
                    stream: PlayableStream(
                      url: url,
                      format: format,
                      headers: headers,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('立即播放'),
            ),
          ],
        ),
      ),
    );

    titleCtrl.dispose();
    urlCtrl.dispose();
    for (final row in headerRows) {
      row.key.dispose();
      row.value.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloader = ref.watch(downloadServiceProvider);
    final width = MediaQuery.sizeOf(context).width;
    final gridColumns = width >= 960 ? 4 : (width >= 600 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('视频工具箱'),
        actions: [
          IconButton(
            tooltip: '刷新存储统计',
            onPressed: _refreshStorageUsage,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: StreamBuilder<List<DownloadTaskRecord>>(
        stream: downloader.tasksStream,
        initialData: downloader.currentTasks,
        builder: (context, snap) {
          final allTasks = snap.data ?? const [];
          final filteredTasks = allTasks.where((t) {
            return switch (_filter) {
              _DownloadFilter.all => true,
              _DownloadFilter.active =>
                t.status == DownloadStatus.downloading ||
                    t.status == DownloadStatus.queued ||
                    t.status == DownloadStatus.paused,
              _DownloadFilter.completed =>
                t.status == DownloadStatus.completed,
              _DownloadFilter.failed => t.status == DownloadStatus.failed,
            };
          }).toList();

          final totalBytes = _usageInfo?.usedBytes ??
              allTasks.fold<int>(0, (sum, t) => sum + t.downloadedBytes);
          final completedCount = _usageInfo?.completedCount ??
              allTasks
                  .where((t) => t.status == DownloadStatus.completed)
                  .length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              // 1. 实用工具快捷网格
              Text(
                '实用工具',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: gridColumns,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: width >= 600 ? 1.6 : 1.45,
                children: [
                  _ToolEntryCard(
                    icon: Icons.link_rounded,
                    color: Colors.indigo,
                    title: '直链极速播',
                    subtitle: '支持自定义 Header / M3U8',
                    onTap: _openDirectUrlDialog,
                  ),
                  _ToolEntryCard(
                    icon: Icons.video_library_rounded,
                    color: Colors.teal,
                    title: '本地视频播放',
                    subtitle: '浏览相册与磁盘视频文件',
                    onTap: () => context.push(AppRoutePaths.localVideos),
                  ),
                  _ToolEntryCard(
                    icon: Icons.dashboard_customize_rounded,
                    color: Colors.deepOrange,
                    title: '布局预览工坊',
                    subtitle: '调试 7 种 YSP 排版与生成 JSON',
                    onTap: () => context.push(AppRoutePaths.stylePreview),
                  ),
                  _ToolEntryCard(
                    icon: Icons.terminal_rounded,
                    color: Colors.blueGrey,
                    title: '源调试日志台',
                    subtitle: '实时排错输出与日志导出',
                    onTap: () => context.push(AppRoutePaths.sourceLogs),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // 2. 离线缓存统计与批量控制面板
              Row(
                children: [
                  Text(
                    '离线缓存管理',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (allTasks.isNotEmpty) ...[
                    TextButton.icon(
                      onPressed: () async {
                        await downloader.resumeAll();
                        _refreshStorageUsage();
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('全部开始'),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        await downloader.pauseAll();
                        _refreshStorageUsage();
                      },
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: const Text('全部暂停'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // 存储占用统计卡片
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primaryContainer.withValues(alpha: 0.75),
                      theme.colorScheme.secondaryContainer
                          .withValues(alpha: 0.55),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: theme.colorScheme.primary,
                      child: Icon(
                        Icons.sd_storage_rounded,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '已使用缓存空间：${_formatBytes(totalBytes)}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '共 ${allTasks.length} 个缓存任务 · 已完成 $completedCount 个',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 任务状态过滤胶囊
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _DownloadFilter.values.map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),

              if (filteredTasks.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_download_outlined,
                        size: 44,
                        color: theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        allTasks.isEmpty
                            ? '暂无离线缓存任务\n可在视频详情页或短视频页点击「缓存」按钮添加'
                            : '当前筛选分类下暂无缓存任务',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredTasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final task = filteredTasks[idx];
                    return _DownloadTaskCard(
                      task: task,
                      formatBytes: _formatBytes,
                      onOpenPlay: task.status == DownloadStatus.completed
                          ? () {
                              context.push(
                                AppRoutePaths.directPlay,
                                extra: DirectPlayRouteArgs(
                                  title: task.episodeTitle.isNotEmpty
                                      ? '${task.title} - ${task.episodeTitle}'
                                      : task.title,
                                  subtitle: '离线本地缓存播放',
                                  stream: PlayableStream(
                                    url: task.localPath ?? task.sourceUrl,
                                  ),
                                ),
                              );
                            }
                          : null,
                      onPause: () => downloader.pause(task.taskId),
                      onResume: () => downloader.resume(task.taskId),
                      onRetry: () => downloader.retry(task.taskId),
                      onDelete: () async {
                        await downloader.delete(task.taskId, deleteFiles: true);
                        _refreshStorageUsage();
                      },
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ToolEntryCard extends StatelessWidget {
  const _ToolEntryCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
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
    final pct = (task.progress.clamp(0.0, 1.0) * 100).toStringAsFixed(0);
    final (statusLabel, statusColor) = switch (task.status) {
      DownloadStatus.queued => ('排队中', Colors.blueGrey),
      DownloadStatus.downloading => ('下载中', theme.colorScheme.primary),
      DownloadStatus.paused => ('已暂停', Colors.orange),
      DownloadStatus.completed => ('已完成', Colors.green),
      DownloadStatus.failed => ('下载失败', Colors.red),
    };

    final segText = task.totalSegments > 0
        ? '${task.completedSegments}/${task.totalSegments} 片'
        : formatBytes(task.downloadedBytes);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpenPlay,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 74,
                  child: (task.coverUrl != null &&
                          task.coverUrl!.startsWith('http'))
                      ? CachedNetworkImage(
                          imageUrl: task.coverUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                            child: const Icon(Icons.movie_outlined),
                          ),
                        )
                      : Container(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.movie_outlined),
                        ),
                ),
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
                            task.episodeTitle.isNotEmpty
                                ? '${task.title} · ${task.episodeTitle}'
                                : task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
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
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: task.progress.clamp(0.0, 1.0),
                        minHeight: 5,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text(
                          '$pct% · $segText',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (task.totalBytes > 0)
                          Text(
                            ' / ${formatBytes(task.totalBytes)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    if (task.errorMessage != null &&
                        task.errorMessage!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          task.errorMessage!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.colorScheme.error,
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
                  tooltip: '离线播放',
                  onPressed: onOpenPlay,
                  icon: const Icon(
                    Icons.play_circle_filled_rounded,
                    color: Colors.green,
                  ),
                ),
              IconButton(
                tooltip: '删除任务',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
