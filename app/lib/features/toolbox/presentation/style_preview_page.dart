import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

/// 模拟设备视口尺寸预设。
enum _PreviewViewport {
  phone(375, '手机端 (375px)'),
  tablet(840, '平板端 (840px)'),
  desktop(1200, '桌面端 (1200px)');

  const _PreviewViewport(this.width, this.label);
  final double width;
  final String label;
}

/// 响应式排版布局预览工坊（实时预览 7 种 LayoutHint 效果与密度并导出标准 ContentSection JSON）。
class StylePreviewPage extends StatefulWidget {
  const StylePreviewPage({super.key});

  @override
  State<StylePreviewPage> createState() => _StylePreviewPageState();
}

class _StylePreviewPageState extends State<StylePreviewPage> {
  LayoutHint _selectedHint = LayoutHint.posterGrid;
  _PreviewViewport _viewport = _PreviewViewport.phone;
  bool _showTitle = true;
  bool _showBadge = true;
  bool _showScore = true;
  bool _showDuration = true;
  double _cardRadius = 12.0;

  static const List<MediaItem> _sampleItems = [
    MediaItem(
      id: 'sample_1',
      sourceId: 'demo.open',
      title: 'Big Buck Bunny 4K',
      subtitle: 'Blender 开源动画典藏版',
      badge: '4K HDR',
      score: '9.4',
      durationText: '09:56',
      aspectRatio: 0.67,
    ),
    MediaItem(
      id: 'sample_2',
      sourceId: 'demo.open',
      title: 'Sintel 龙与少女',
      subtitle: '奇幻动作短片',
      badge: '完结',
      score: '9.2',
      durationText: '14:48',
      aspectRatio: 1.5,
    ),
    MediaItem(
      id: 'sample_3',
      sourceId: 'demo.open',
      title: 'Tears of Steel',
      subtitle: '实拍结合特效科幻短片',
      badge: '杜比视界',
      score: '8.9',
      durationText: '12:14',
      aspectRatio: 0.8,
    ),
    MediaItem(
      id: 'sample_4',
      sourceId: 'demo.open',
      title: 'Cosmos Laundromat',
      subtitle: '荒诞哲学动画短片',
      badge: '精选',
      score: '9.0',
      durationText: '12:10',
      aspectRatio: 1.25,
    ),
    MediaItem(
      id: 'sample_5',
      sourceId: 'demo.open',
      title: 'Spring 春之牧歌',
      subtitle: '自然生态微电影',
      badge: 'HD',
      score: '9.5',
      durationText: '07:44',
      aspectRatio: 0.72,
    ),
    MediaItem(
      id: 'sample_6',
      sourceId: 'demo.open',
      title: 'Charge 极光充能',
      subtitle: 'Blender 实时渲染技术演示',
      badge: '60FPS',
      score: '9.1',
      durationText: '03:54',
      aspectRatio: 1.77,
    ),
  ];

  String _generateSectionJson() {
    final section = ContentSection(
      id: 'sec_${_selectedHint.name}',
      title: '${_hintLabel(_selectedHint)}示例分区',
      layoutHint: _selectedHint,
      moreTarget: PageTarget(
        type: 'category',
        id: 'featured',
        title: '更多${_hintLabel(_selectedHint)}',
      ),
      items: _sampleItems.take(2).toList(),
      cacheTtlSec: 300,
    );
    return const JsonEncoder.withIndent('  ').convert(section.toJson());
  }

  String _hintLabel(LayoutHint hint) {
    return switch (hint) {
      LayoutHint.posterGrid => '竖版海报网格',
      LayoutHint.landscapeGrid => '横版缩略图网格',
      LayoutHint.waterfall => '自适应瀑布流',
      LayoutHint.bannerCarousel => '顶部轮播横幅',
      LayoutHint.horizontalRail => '横向单行推荐栏',
      LayoutHint.shortFeed => '竖屏短视频沉浸卡片',
      LayoutHint.compactList => '紧凑文字列表',
    };
  }

  int _resolveGridColumns(LayoutHint hint, double width) {
    if (hint == LayoutHint.posterGrid) {
      if (width >= 1000) return 6;
      if (width >= 720) return 4;
      return 3;
    }
    if (hint == LayoutHint.landscapeGrid || hint == LayoutHint.shortFeed) {
      if (width >= 1000) return 4;
      if (width >= 720) return 3;
      return 2;
    }
    if (hint == LayoutHint.waterfall) {
      if (width >= 1000) return 4;
      if (width >= 720) return 3;
      return 2;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final jsonSnippet = _generateSectionJson();

    final controlsPanel = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '1. 选择 LayoutHint 语义排版',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: LayoutHint.values.map((hint) {
            return ChoiceChip(
              label: Text(_hintLabel(hint)),
              selected: _selectedHint == hint,
              onSelected: (_) => setState(() => _selectedHint = hint),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          '2. 模拟响应式视口宽度',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        SegmentedButton<_PreviewViewport>(
          segments: _PreviewViewport.values
              .map(
                (v) => ButtonSegment(
                  value: v,
                  label: Text(v.label.split(' ').first),
                ),
              )
              .toList(),
          selected: {_viewport},
          onSelectionChanged: (set) => setState(() => _viewport = set.first),
        ),
        const SizedBox(height: 14),
        Text(
          '3. 卡片视觉元素开关与圆角',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('显示视频标题与副标题'),
          value: _showTitle,
          onChanged: (v) => setState(() => _showTitle = v),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('显示右上角标签徽章（4K / 完结）'),
          value: _showBadge,
          onChanged: (v) => setState(() => _showBadge = v),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('显示评分角标'),
          value: _showScore,
          onChanged: (v) => setState(() => _showScore = v),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('显示时长角标'),
          value: _showDuration,
          onChanged: (v) => setState(() => _showDuration = v),
        ),
        Row(
          children: [
            const Text('卡片圆角'),
            Expanded(
              child: Slider(
                value: _cardRadius,
                min: 0,
                max: 24,
                divisions: 12,
                onChanged: (v) => setState(() => _cardRadius = v),
              ),
            ),
            Text('${_cardRadius.round()}px'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              '4. 标准 YSP-v2 ContentSection JSON',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: jsonSnippet));
                if (!mounted) return;
                messenger.showSnackBar(
                  const SnackBar(content: Text('已复制 ContentSection JSON 片段')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('复制片段'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.brightness == Brightness.dark
                ? const Color(0xFF14161A)
                : const Color(0xFFF4F6F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            jsonSnippet,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
          ),
        ),
      ],
    );

    final previewPane = Container(
      color: theme.colorScheme.surfaceContainerLowest,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.preview_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                '实时渲染效果 · ${_hintLabel(_selectedHint)} · ${_viewport.label}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: _viewport.width),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.6),
                      ),
                    ),
                    child: _buildPreviewLayout(theme),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('布局预览工坊')),
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 6, child: previewPane),
                VerticalDivider(
                  width: 1,
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
                Expanded(flex: 4, child: controlsPanel),
              ],
            )
          : Column(
              children: [
                Expanded(flex: 5, child: previewPane),
                const Divider(height: 1),
                Expanded(flex: 5, child: controlsPanel),
              ],
            ),
    );
  }

  Widget _buildPreviewLayout(ThemeData theme) {
    final cols = _resolveGridColumns(_selectedHint, _viewport.width);

    switch (_selectedHint) {
      case LayoutHint.bannerCarousel:
        return SizedBox(
          height: 190,
          child: PageView.builder(
            itemCount: 3,
            itemBuilder: (ctx, idx) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _buildSampleCard(theme, _sampleItems[idx], ratio: 16 / 9),
            ),
          ),
        );

      case LayoutHint.horizontalRail:
        return SizedBox(
          height: 210,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _sampleItems.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (ctx, idx) => SizedBox(
              width: 132,
              child: _buildSampleCard(theme, _sampleItems[idx], ratio: 0.68),
            ),
          ),
        );

      case LayoutHint.compactList:
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _sampleItems.length,
          separatorBuilder: (_, _) => const Divider(height: 12),
          itemBuilder: (ctx, idx) {
            final item = _sampleItems[idx];
            return Row(
              children: [
                Container(
                  width: 84,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.primaries[idx % Colors.primaries.length]
                            .withValues(alpha: 0.7),
                        theme.colorScheme.primaryContainer,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(_cardRadius),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.play_circle_outline_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_showTitle)
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      if (_showTitle && item.subtitle != null)
                        Text(
                          item.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (_showScore && item.score != null)
                  Text(
                    item.score!,
                    style: const TextStyle(
                      color: Colors.amber,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            );
          },
        );

      case LayoutHint.waterfall:
        final buckets = List.generate(cols, (_) => <int>[]);
        for (var i = 0; i < _sampleItems.length; i++) {
          buckets[i % cols].add(i);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(cols, (colIdx) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: colIdx < cols - 1 ? 10 : 0),
                child: Column(
                  children: buckets[colIdx].map((idx) {
                    final item = _sampleItems[idx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildSampleCard(
                        theme,
                        item,
                        ratio: item.aspectRatio ?? 0.8,
                      ),
                    );
                  }).toList(),
                ),
              ),
            );
          }),
        );

      case LayoutHint.posterGrid:
      case LayoutHint.landscapeGrid:
      case LayoutHint.shortFeed:
        final ratio = switch (_selectedHint) {
          LayoutHint.posterGrid => 0.67,
          LayoutHint.landscapeGrid => 1.65,
          LayoutHint.shortFeed => 0.60,
          _ => 0.75,
        };
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: _showTitle ? ratio * 0.78 : ratio,
          ),
          itemCount: _sampleItems.length,
          itemBuilder: (ctx, idx) =>
              _buildSampleCard(theme, _sampleItems[idx], ratio: ratio),
        );
    }
  }

  Widget _buildSampleCard(
    ThemeData theme,
    MediaItem item, {
    required double ratio,
  }) {
    final seedColor =
        Colors.primaries[item.title.length % Colors.primaries.length];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: ratio,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_cardRadius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  seedColor.withValues(alpha: 0.78),
                  theme.colorScheme.primaryContainer,
                ],
              ),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Icon(
                    Icons.movie_creation_outlined,
                    color: Colors.white70,
                    size: 32,
                  ),
                ),
                if (_showBadge && item.badge != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.badge!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (_showScore && item.score != null)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        item.score!,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (_showDuration && item.durationText != null)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        item.durationText!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_showTitle) ...[
          const SizedBox(height: 5),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (item.subtitle != null)
            Text(
              item.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ],
    );
  }
}
