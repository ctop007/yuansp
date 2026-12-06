import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_cover_image.dart';
import '../../../shared/widgets/responsive_breakpoints.dart';
import '../../../shared/widgets/section_renderer.dart';
import '../../../shared/widgets/state_views.dart';

/// 追剧收藏与观看历史双 Tab 页面（支持置顶管理、一键断点续播与历史清理）。
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key, this.initialTabIndex = 0});

  /// 默认激活的页签索引（0 为收藏，1 为观看历史）。
  final int initialTabIndex;

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('书架与历史'),
        actions: [
          IconButton(
            tooltip: '全局搜索',
            onPressed: () => context.push(AppRoutePaths.search),
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              height: 40,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.mutedSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.cardBorder),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.shadow,
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                tabs: const [
                  Tab(text: '追剧书架'),
                  Tab(text: '观看历史'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _FavoritesShelfTab(),
          _WatchHistoryTab(),
        ],
      ),
    );
  }
}

/// 追剧书架 Tab：展示收藏列表、支持置顶与取消收藏。
class _FavoritesShelfTab extends ConsumerWidget {
  const _FavoritesShelfTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesProvider);
    final allSources =
        ref.watch(allInstalledSourcesProvider).value ??
        const <InstalledSourceEntry>[];
    final sourceMap = <String, InstalledSourceEntry>{
      for (final entry in allSources) entry.manifest.id: entry,
    };

    return favoritesAsync.when(
      loading: () => const AppLoadingView(message: '正在读取追剧书架...'),
      error: (err, _) => AppErrorView(error: err, title: '读取追剧书架失败'),
      data: (favorites) {
        if (favorites.isEmpty) {
          return AppEmptyView(
            icon: Icons.bookmarks_outlined,
            title: '追剧书架空空如也',
            subtitle: '在影片详情页或短视频页点击「收藏」后，影片会自动同步到这里，置顶影片会优先排在最前。',
            actionLabel: '去首页逛逛',
            onAction: () => context.go(AppRoutePaths.home),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final spec = ResponsiveBreakpoints.gridSpecFor(
              LayoutHint.posterGrid,
              width,
            );
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);

            return GridView.builder(
              padding: EdgeInsets.fromLTRB(
                spec.horizontalPadding,
                16,
                spec.horizontalPadding,
                28,
              ),
              gridDelegate: spec.buildSliverDelegate(
                width,
                textScale: textScale,
              ),
              itemCount: favorites.length,
              itemBuilder: (context, index) {
                final fav = favorites[index];
                final sourceEntry = sourceMap[fav.sourceId];
                final item = _reconstructFavoriteItem(fav);
                return _FavoriteCard(
                  favorite: fav,
                  item: item,
                  sourceName: sourceEntry?.manifest.name ?? fav.sourceId,
                  onTap: () => _openFavorite(context, fav, item, sourceEntry),
                  onTogglePin: () => ref
                      .read(appDatabaseProvider)
                      .setFavoritePinned(fav.id, !fav.pinned),
                  onRemove: () =>
                      ref.read(appDatabaseProvider).removeFavorite(fav.id),
                );
              },
            );
          },
        );
      },
    );
  }

  MediaItem _reconstructFavoriteItem(Favorite fav) {
    if (fav.extraJson.trim().isNotEmpty && fav.extraJson.trim() != '{}') {
      try {
        final decoded = jsonDecode(fav.extraJson);
        if (decoded is Map<String, dynamic>) {
          return MediaItem.fromJson(decoded, fallbackSourceId: fav.sourceId);
        }
      } catch (_) {
        // 损坏的缓存扩展字段安全降级重建
      }
    }

    return MediaItem(
      id: fav.videoId,
      sourceId: fav.sourceId,
      title: fav.title,
      subtitle: fav.subtitle,
      score: fav.score,
      cover: fav.coverUrl != null && fav.coverUrl!.isNotEmpty
          ? MediaResource(url: fav.coverUrl!)
          : null,
      isShortVideo: fav.isShortVideo,
      detailTarget: fav.isShortVideo
          ? null
          : PageTarget(type: 'detail', id: fav.videoId, title: fav.title),
    );
  }

  void _openFavorite(
    BuildContext context,
    Favorite fav,
    MediaItem item,
    InstalledSourceEntry? sourceEntry,
  ) {
    if (fav.sourceId == 'local.device') {
      context.push(
        AppRoutePaths.shortFeed,
        extra: ShortFeedRouteArgs(
          items: [item],
          initialIndex: 0,
          isLocalFeed: true,
        ),
      );
      return;
    }

    if (sourceEntry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('所属视频源「${fav.sourceId}」尚未安装，请先在「源」中扫描导入'),
        ),
      );
      return;
    }

    final normalizedItem = (item.detailTarget == null &&
            item.nextTarget == null &&
            !fav.isShortVideo)
        ? MediaItem(
            id: item.id.isNotEmpty ? item.id : fav.videoId,
            sourceId: fav.sourceId,
            title: item.title.isNotEmpty ? item.title : fav.title,
            subtitle: item.subtitle ?? fav.subtitle,
            summary: item.summary,
            cover: item.cover ??
                (fav.coverUrl != null ? MediaResource(url: fav.coverUrl!) : null),
            score: item.score ?? fav.score,
            playStream: item.playStream,
            detailTarget: PageTarget(
              type: 'detail',
              id: fav.videoId,
              title: fav.title,
            ),
            extra: item.extra,
          )
        : item;

    navigateByMediaItem(
      context,
      sourceEntry.manifest,
      normalizedItem,
      [normalizedItem],
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    required this.favorite,
    required this.item,
    required this.sourceName,
    required this.onTap,
    required this.onTogglePin,
    required this.onRemove,
  });

  final Favorite favorite;
  final MediaItem item;
  final String sourceName;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mergedSubtitle = (item.subtitle?.trim().isNotEmpty ?? false)
        ? '${item.subtitle!.trim()} · $sourceName'
        : sourceName;
    final displayItem = MediaItem(
      id: item.id,
      sourceId: item.sourceId,
      title: item.title,
      subtitle: mergedSubtitle,
      summary: item.summary,
      cover: item.cover,
      aspectRatio: item.aspectRatio,
      badge: favorite.pinned ? '置顶' : item.badge,
      score: item.score,
      durationSec: item.durationSec,
      durationText: item.durationText,
      likeCount: item.likeCount,
      updatedAt: item.updatedAt,
      tags: item.tags,
      creatorId: item.creatorId,
      creatorName: item.creatorName,
      creatorAvatar: item.creatorAvatar,
      hasCreatorPage: item.hasCreatorPage,
      playStream: item.playStream,
      detailTarget: item.detailTarget,
      nextTarget: item.nextTarget,
      canDownload: item.canDownload,
      isShortVideo: item.isShortVideo,
      extra: item.extra,
    );

    return Stack(
      children: [
        MediaCard(
          item: displayItem,
          layoutHint: LayoutHint.posterGrid,
          onTap: onTap,
          onLongPress: () => _showActionSheet(context),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Material(
            color: Colors.black.withValues(alpha: 0.56),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.more_horiz_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              onSelected: (value) {
                if (value == 'pin') {
                  onTogglePin();
                } else if (value == 'remove') {
                  onRemove();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'pin',
                  child: Row(
                    children: [
                      Icon(
                        favorite.pinned
                            ? Icons.push_pin_outlined
                            : Icons.push_pin_rounded,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(favorite.pinned ? '取消置顶' : '置顶影片'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'remove',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '移出书架',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showActionSheet(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                favorite.pinned
                    ? Icons.push_pin_outlined
                    : Icons.push_pin_rounded,
              ),
              title: Text(favorite.pinned ? '取消置顶' : '置顶到书架最前'),
              onTap: () => Navigator.pop(context, 'pin'),
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                '取消收藏并移出书架',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (action == 'pin') {
      onTogglePin();
    } else if (action == 'remove') {
      onRemove();
    }
  }
}

/// 观看历史 Tab：展示剧集、精确播放进度、相对时间，支持一键断点续播与单条/批量清理。
class _WatchHistoryTab extends ConsumerWidget {
  const _WatchHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historiesAsync = ref.watch(watchHistoriesProvider);
    final allSources =
        ref.watch(allInstalledSourcesProvider).value ??
        const <InstalledSourceEntry>[];
    final sourceMap = <String, InstalledSourceEntry>{
      for (final entry in allSources) entry.manifest.id: entry,
    };

    return historiesAsync.when(
      loading: () => const AppLoadingView(message: '正在读取观看历史...'),
      error: (err, _) => AppErrorView(error: err, title: '读取观看历史失败'),
      data: (histories) {
        if (histories.isEmpty) {
          return AppEmptyView(
            icon: Icons.history_toggle_off_rounded,
            title: '暂无观看记录',
            subtitle: '播放任意视频后会自动记录剧集与断点位置，下次点击即可无缝续播。',
            actionLabel: '去首页找片',
            onAction: () => context.go(AppRoutePaths.home),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final padding = ResponsiveBreakpoints.pagePaddingForWidth(width);
            final columns = width < 760 ? 1 : 2;
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(padding, 14, padding, 8),
                    child: Row(
                      children: [
                        Text(
                          '共 ${histories.length} 条播放记录',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.appColors.subtleText,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _confirmClearAll(context, ref),
                          icon: const Icon(
                            Icons.delete_sweep_outlined,
                            size: 18,
                          ),
                          label: const Text('清空全部'),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(padding, 4, padding, 28),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 112.0 * textScale.clamp(1.0, 1.35),
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final record = histories[index];
                        final sourceEntry = sourceMap[record.sourceId];
                        return Dismissible(
                          key: ValueKey(record.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.error,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white,
                            ),
                          ),
                          onDismissed: (_) => ref
                              .read(appDatabaseProvider)
                              .deleteWatchHistory(record.id),
                          child: _HistoryItemCard(
                            record: record,
                            sourceName:
                                sourceEntry?.manifest.name ?? record.sourceId,
                            onTap: () =>
                                _resumePlayback(context, record, sourceEntry),
                            onDelete: () => ref
                                .read(appDatabaseProvider)
                                .deleteWatchHistory(record.id),
                          ),
                        );
                      },
                      childCount: histories.length,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空观看历史'),
        content: const Text('确定要清空所有本地观看历史与断点续播进度吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appDatabaseProvider).clearWatchHistories();
    }
  }

  MediaItem _reconstructHistoryItem(WatchHistory record) {
    if (record.extraJson.trim().isNotEmpty &&
        record.extraJson.trim() != '{}') {
      try {
        final decoded = jsonDecode(record.extraJson);
        if (decoded is Map<String, dynamic>) {
          return MediaItem.fromJson(
            decoded,
            fallbackSourceId: record.sourceId,
          );
        }
      } catch (_) {
        // 损坏的扩展字段安全降级
      }
    }

    return MediaItem(
      id: record.videoId,
      sourceId: record.sourceId,
      title: record.title,
      cover: record.coverUrl != null && record.coverUrl!.isNotEmpty
          ? MediaResource(url: record.coverUrl!)
          : null,
      isShortVideo: record.isShortVideo,
      detailTarget: record.isShortVideo
          ? null
          : PageTarget(
              type: 'detail',
              id: record.videoId,
              title: record.title,
            ),
    );
  }

  void _resumePlayback(
    BuildContext context,
    WatchHistory record,
    InstalledSourceEntry? sourceEntry,
  ) {
    final item = _reconstructHistoryItem(record);
    if (record.sourceId == 'local.device') {
      context.push(
        AppRoutePaths.shortFeed,
        extra: ShortFeedRouteArgs(
          items: [item],
          initialIndex: 0,
          isLocalFeed: true,
          initialPositionMs: record.positionMs,
        ),
      );
      return;
    }

    if (sourceEntry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('所属视频源「${record.sourceId}」尚未安装，请先在「源」中扫描导入'),
        ),
      );
      return;
    }

    if (record.isShortVideo) {
      context.push(
        AppRoutePaths.shortFeed,
        extra: ShortFeedRouteArgs(
          source: sourceEntry.manifest,
          items: [item],
          initialIndex: 0,
        ),
      );
      return;
    }

    final target =
        item.detailTarget ??
        PageTarget(type: 'detail', id: record.videoId, title: record.title);
    context.push(
      AppRoutePaths.detail,
      extra: DetailRouteArgs(
        source: sourceEntry.manifest,
        target: target,
        item: item,
        initialEpisodeId:
            record.episodeId.isEmpty ? null : record.episodeId,
        initialRouteIndex: record.routeIndex,
        initialPositionMs: record.positionMs,
      ),
    );
  }
}

class _HistoryItemCard extends StatelessWidget {
  const _HistoryItemCard({
    required this.record,
    required this.sourceName,
    required this.onTap,
    required this.onDelete,
  });

  final WatchHistory record;
  final String sourceName;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    final hasDuration = record.durationMs > 0;
    final ratio = hasDuration
        ? (record.positionMs / record.durationMs).clamp(0.0, 1.0)
        : 0.0;
    final percent = (ratio * 100).round();
    final progressLabel = hasDuration
        ? '$percent% · ${formatDurationMs(record.positionMs)} / ${formatDurationMs(record.durationMs)}'
        : (record.positionMs > 0
              ? '已播 ${formatDurationMs(record.positionMs)}'
              : '刚刚观看');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 128,
                height: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MediaCoverImage(
                        url: record.coverUrl,
                        fit: BoxFit.cover,
                      ),
                      Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                      if (record.isShortVideo)
                        Positioned(
                          top: 5,
                          left: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.9,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '短视频',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _formatRelativeTime(record.updatedAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.subtleText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: colors.pillBackground,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            sourceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        if (record.episodeTitle.trim().isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              record.episodeTitle.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colors.subtleText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const Spacer(),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: hasDuration ? ratio : 0.0,
                        minHeight: 4,
                        backgroundColor: colors.mutedSurface,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            progressLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.subtleText,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: onDelete,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: colors.subtleText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatRelativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    if (diff.inDays == 1) return '昨天';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    final mm = dateTime.month.toString().padLeft(2, '0');
    final dd = dateTime.day.toString().padLeft(2, '0');
    return '$mm-$dd';
  }
}
