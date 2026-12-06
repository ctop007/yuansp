import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ysp_engine/ysp_engine.dart';

import '../../../core/providers/app_providers.dart';

/// 源运行时实时日志控制台页面（支持按源 ID、日志级别及关键词实时筛选与一键复制）。
class SourceLogsPage extends ConsumerWidget {
  const SourceLogsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(sourceLogsProvider);
    return _SourceLogsView(logs: logsAsync.value ?? const []);
  }
}

class _SourceLogsView extends StatefulWidget {
  const _SourceLogsView({required this.logs});

  final List<SourceLogEntry> logs;

  @override
  State<_SourceLogsView> createState() => _SourceLogsViewState();
}

class _SourceLogsViewState extends State<_SourceLogsView> {
  final ScrollController _scrollController = ScrollController();

  String _selectedSourceId = '';
  SourceLogLevel? _selectedLevel;
  String _keyword = '';
  bool _autoScroll = true;

  @override
  void didUpdateWidget(covariant _SourceLogsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_autoScroll && widget.logs.length > oldWidget.logs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<SourceLogEntry> get _filteredLogs {
    return widget.logs.where((entry) {
      if (_selectedSourceId.isNotEmpty &&
          entry.sourceId != _selectedSourceId) {
        return false;
      }
      if (_selectedLevel != null && entry.level != _selectedLevel) {
        return false;
      }
      if (_keyword.trim().isNotEmpty) {
        final q = _keyword.trim().toLowerCase();
        return entry.message.toLowerCase().contains(q) ||
            entry.sourceId.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  String _formatTimestamp(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    final ms = dt.millisecond.toString().padLeft(3, '0');
    return '$hh:$mm:$ss.$ms';
  }

  Future<void> _copyFilteredLogs(List<SourceLogEntry> entries) async {
    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前筛选下暂无日志可复制')),
      );
      return;
    }
    final buffer = StringBuffer();
    for (final e in entries) {
      buffer.writeln(
        '[${_formatTimestamp(e.timestamp)}] [${e.level.name.toUpperCase()}] [${e.sourceId}] ${e.message}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制 ${entries.length} 条日志到剪贴板')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sourceIds = widget.logs.map((e) => e.sourceId).toSet().toList()
      ..sort();
    final filtered = _filteredLogs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('源调试日志台'),
        actions: [
          IconButton(
            tooltip: _autoScroll ? '关闭自动滚动' : '开启自动滚动',
            onPressed: () => setState(() => _autoScroll = !_autoScroll),
            icon: Icon(
              _autoScroll
                  ? Icons.vertical_align_bottom_rounded
                  : Icons.pause_circle_outline_rounded,
            ),
          ),
          IconButton(
            tooltip: '复制全部日志',
            onPressed: () => _copyFilteredLogs(filtered),
            icon: const Icon(Icons.copy_all_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: '搜索日志关键字...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (v) => setState(() => _keyword = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: sourceIds.contains(_selectedSourceId)
                        ? _selectedSourceId
                        : '',
                    isExpanded: true,
                    decoration: InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('全部源')),
                      ...sourceIds.map(
                        (id) => DropdownMenuItem(
                          value: id,
                          child: Text(id, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => _selectedSourceId = v ?? ''),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text('全部 (${widget.logs.length})'),
                    selected: _selectedLevel == null,
                    onSelected: (_) => setState(() => _selectedLevel = null),
                  ),
                ),
                ...SourceLogLevel.values.map((lvl) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(_levelLabel(lvl)),
                      selected: _selectedLevel == lvl,
                      onSelected: (_) => setState(
                        () => _selectedLevel = _selectedLevel == lvl ? null : lvl,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      widget.logs.isEmpty
                          ? '暂无源运行日志，访问源首页或触发解析后将实时呈现排错输出'
                          : '当前筛选条件下无匹配日志',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (ctx, idx) {
                      final entry = filtered[idx];
                      final color = _levelColor(entry.level, theme);
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: color.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _levelLabel(entry.level),
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  entry.sourceId,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  _formatTimestamp(entry.timestamp),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFamily: 'monospace',
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            SelectableText(
                              entry.message,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _levelLabel(SourceLogLevel level) {
    return switch (level) {
      SourceLogLevel.debug => 'DEBUG',
      SourceLogLevel.info => 'INFO',
      SourceLogLevel.warn => 'WARN',
      SourceLogLevel.error => 'ERROR',
    };
  }

  Color _levelColor(SourceLogLevel level, ThemeData theme) {
    return switch (level) {
      SourceLogLevel.debug => theme.colorScheme.onSurfaceVariant,
      SourceLogLevel.info => Colors.blue,
      SourceLogLevel.warn => Colors.orange,
      SourceLogLevel.error => Colors.red,
    };
  }
}
