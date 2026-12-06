import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/navigation/app_routes.dart';

/// 本地视频条目元数据。
class _LocalVideoEntry {
  const _LocalVideoEntry({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modifiedAt;
}

/// 排序方式。
enum _LocalSortMode {
  dateDesc('最近修改'),
  nameAsc('名称正序'),
  sizeDesc('文件大小');

  const _LocalSortMode(this.label);
  final String label;
}

/// 本地相册与磁盘目录视频浏览器页面。
class LocalVideosPage extends ConsumerStatefulWidget {
  const LocalVideosPage({super.key});

  @override
  ConsumerState<LocalVideosPage> createState() => _LocalVideosPageState();
}

class _LocalVideosPageState extends ConsumerState<LocalVideosPage> {
  static const Set<String> _videoExtensions = {
    '.mp4',
    '.mkv',
    '.mov',
    '.avi',
    '.m3u8',
    '.webm',
    '.flv',
    '.ts',
  };

  final List<_LocalVideoEntry> _entries = [];
  bool _scanning = false;
  String _searchQuery = '';
  _LocalSortMode _sortMode = _LocalSortMode.dateDesc;

  Future<void> _pickVideoFiles() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: '选择本地视频文件（支持多选）',
        type: FileType.custom,
        allowedExtensions: _videoExtensions
            .map((e) => e.replaceFirst('.', ''))
            .toList(),
      );
      if (picked.isEmpty) return;

      final existingPaths = _entries.map((e) => e.path).toSet();
      var addedCount = 0;

      for (final file in picked) {
        final filePath = file.path;
        if (filePath == null || filePath.isEmpty) continue;
        if (!existingPaths.add(filePath)) continue;

        final stat = await File(filePath).stat();
        final sizeBytes = file.lengthSync() ?? (await file.length()) ?? stat.size;
        _entries.add(
          _LocalVideoEntry(
            path: filePath,
            name: file.name,
            sizeBytes: sizeBytes,
            modifiedAt: stat.modified,
          ),
        );
        addedCount++;
      }

      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已添加 $addedCount 个本地视频文件')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('选择视频文件失败：$e')),
        );
      }
    }
  }

  Future<void> _scanDirectory() async {
    try {
      final dirUri = await FilePicker.pickDirectory(
        dialogTitle: '选择要扫描的视频文件夹',
      );
      if (dirUri == null) return;

      final dirPath = dirUri.scheme == 'file'
          ? dirUri.toFilePath()
          : dirUri.path;
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('当前平台路径无法直接作为本地目录读取，请使用多选文件')),
          );
        }
        return;
      }

      setState(() => _scanning = true);
      final existingPaths = _entries.map((e) => e.path).toSet();
      var foundCount = 0;

      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (!_videoExtensions.contains(ext)) continue;
        if (!existingPaths.add(entity.path)) continue;

        try {
          final stat = await entity.stat();
          _entries.add(
            _LocalVideoEntry(
              path: entity.path,
              name: p.basename(entity.path),
              sizeBytes: stat.size,
              modifiedAt: stat.modified,
            ),
          );
          foundCount++;
        } catch (_) {}
      }

      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('扫描完成：新发现 $foundCount 个视频文件')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('扫描目录异常：$e')),
        );
      }
    }
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var val = bytes.toDouble();
    var idx = 0;
    while (val >= 1024 && idx < units.length - 1) {
      val /= 1024;
      idx++;
    }
    return '${val.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
  }

  List<_LocalVideoEntry> get _filteredAndSorted {
    final list = _entries.where((e) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return e.name.toLowerCase().contains(q) ||
          e.path.toLowerCase().contains(q);
    }).toList();

    switch (_sortMode) {
      case _LocalSortMode.dateDesc:
        list.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      case _LocalSortMode.nameAsc:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _LocalSortMode.sizeDesc:
        list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _filteredAndSorted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('本地视频播放器'),
        actions: [
          PopupMenuButton<_LocalSortMode>(
            tooltip: '排序方式',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (m) => setState(() => _sortMode = m),
            itemBuilder: (ctx) => _LocalSortMode.values
                .map(
                  (m) => PopupMenuItem(
                    value: m,
                    child: Row(
                      children: [
                        if (m == _sortMode)
                          const Icon(Icons.check_rounded, size: 16)
                        else
                          const SizedBox(width: 16),
                        const SizedBox(width: 8),
                        Text(m.label),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          if (_entries.isNotEmpty)
            IconButton(
              tooltip: '清空当前列表',
              onPressed: () => setState(() => _entries.clear()),
              icon: const Icon(Icons.clear_all_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _pickVideoFiles,
                    icon: const Icon(Icons.video_file_outlined, size: 18),
                    label: const Text('选择视频文件'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _scanning ? null : _scanDirectory,
                    icon: _scanning
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('扫描本地目录'),
                  ),
                ),
              ],
            ),
          ),
          if (_entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: '在已加载的 ${_entries.length} 个本地视频中搜索...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.movie_filter_outlined,
                            size: 56,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '暂未加载本地视频',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '支持 .mp4 / .mkv / .mov / .avi / .m3u8 / .webm 等主流格式，硬件解码全功能播控。',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, idx) {
                      final entry = items[idx];
                      final ext = p
                          .extension(entry.name)
                          .replaceFirst('.', '')
                          .toUpperCase();
                      final dateStr =
                          '${entry.modifiedAt.year}-${entry.modifiedAt.month.toString().padLeft(2, '0')}-${entry.modifiedAt.day.toString().padLeft(2, '0')}';

                      return Card(
                        elevation: 0,
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              ext.isEmpty ? 'VID' : ext,
                              style: TextStyle(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${_formatSize(entry.sizeBytes)} · $dateStr\n${p.dirname(entry.path)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.play_circle_outline_rounded),
                          onTap: () {
                            context.push(
                              AppRoutePaths.directPlay,
                              extra: DirectPlayRouteArgs(
                                title: entry.name,
                                subtitle: entry.path,
                                stream: PlayableStream(url: entry.path),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
