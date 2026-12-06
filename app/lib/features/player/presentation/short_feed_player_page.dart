import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../widgets/dlna_cast_sheet.dart';
import '../widgets/player_cover_image.dart';
import '../widgets/player_settings_sheet.dart';
import '../widgets/ysp_player_surface.dart';

/// 形态 B：抖音式竖屏短视频上下滑沉浸播放页（支持预解析、进度环缓存状态、创作者/标签直达及顶部小窗收起模式）。
class ShortFeedPlayerPage extends ConsumerStatefulWidget {
  const ShortFeedPlayerPage({super.key, required this.args});

  /// 短视频流路由参数。
  final ShortFeedRouteArgs args;

  @override
  ConsumerState<ShortFeedPlayerPage> createState() =>
      _ShortFeedPlayerPageState();
}

class _ShortFeedPlayerPageState extends ConsumerState<ShortFeedPlayerPage> {
  late final PageController _pageController;
  late final YspPlayerController _playerController;
  late final AppDatabase _db;

  late List<MediaItem> _items;
  late int _currentIndex;
  final Map<String, PlayableStream> _resolvedStreams = {};

  bool _miniTopMode = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _nextPage = 2;

  bool _isDraggingProgress = false;
  double _draggingProgressMs = 0.0;

  @override
  void initState() {
    super.initState();
    _db = ref.read(appDatabaseProvider);
    _items = List<MediaItem>.from(widget.args.items);
    _currentIndex = _items.isEmpty
        ? 0
        : widget.args.initialIndex.clamp(0, _items.length - 1);
    _hasMore = widget.args.moreTarget != null;
    _pageController = PageController(initialPage: _currentIndex);

    final settings = ref.read(appSettingsProvider).value ?? const AppSettings();
    _playerController = YspPlayerController(
      initialSettings: settings,
      onEpisodeEndAutoNext: () {
        if (!_playerController.loopPlay &&
            _currentIndex + 1 < _items.length) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        }
      },
    )..setLoopPlay(true); // 短视频流默认开启单条循环，提供沉浸刷看体验

    _playerController.addListener(_onPlayerTick);

    if (_items.isNotEmpty) {
      _activateItem(_currentIndex);
    }
  }

  @override
  void dispose() {
    _playerController.removeListener(_onPlayerTick);
    _pageController.dispose();
    _playerController.dispose();
    super.dispose();
  }

  void _onPlayerTick() {
    if (mounted) setState(() {});
  }

  MediaItem? get _currentItem =>
      _items.isNotEmpty ? _items[_currentIndex.clamp(0, _items.length - 1)] : null;

  Future<PlayableStream?> _resolveItemStream(MediaItem item) async {
    final cached = _resolvedStreams[item.id];
    if (cached != null) return cached;

    if (item.playStream != null && item.playStream!.url.isNotEmpty) {
      _resolvedStreams[item.id] = item.playStream!;
      return item.playStream!;
    }

    final execService = ref.read(sourceExecutionServiceProvider);
    final resolved = await execService.resolvePlayStream(
      widget.args.source,
      episodeId: item.id,
      existing: item.playStream,
    );
    _resolvedStreams[item.id] = resolved;
    return resolved;
  }

  Future<void> _activateItem(int index) async {
    if (index < 0 || index >= _items.length) return;
    final item = _items[index];

    setState(() => _currentIndex = index);

    // 预解析下一条流地址，保障滑动切集秒播
    if (index + 1 < _items.length) {
      _preResolveNext(_items[index + 1]);
    }
    if (index >= _items.length - 2 && _hasMore && !_loadingMore) {
      _loadMoreItems();
    }

    try {
      final stream = await _resolveItemStream(item);
      if (!mounted || _currentIndex != index) return;
      if (stream == null || stream.url.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('该短视频暂未解析到有效播放流')),
        );
        return;
      }

      final settings =
          ref.read(appSettingsProvider).value ?? const AppSettings();
      final proxy = ref.read(mediaProxyProvider);
      final downloader = ref.read(downloadServiceProvider);

      var danmaku = const <DanmakuItem>[];
      if (stream.danmakuUrl != null && stream.danmakuUrl!.isNotEmpty) {
        try {
          danmaku = await ref
              .read(sourceExecutionServiceProvider)
              .loadDanmaku(widget.args.source, stream.danmakuUrl!);
        } catch (_) {}
      }

      if (!mounted || _currentIndex != index) return;
      await _playerController.openStream(
        stream,
        danmaku: danmaku,
        sourceId: widget.args.source.id,
        videoId: item.id,
        episodeId: item.id,
        preferOfflineCache: settings.autoUseOfflineCache,
        proxyServer: proxy,
        downloadService: downloader,
      );

      await _recordShortHistory(item);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is YspException ? e.userMessage : '短视频加载失败：$e'),
        ),
      );
    }
  }

  void _preResolveNext(MediaItem nextItem) {
    if (_resolvedStreams.containsKey(nextItem.id)) return;
    _resolveItemStream(nextItem).catchError((_) => null);
  }

  Future<void> _loadMoreItems() async {
    final target = widget.args.moreTarget;
    if (target == null || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(sourceExecutionServiceProvider)
          .loadSectionPage(widget.args.source, target, page: _nextPage);
      if (!mounted) return;
      final incoming = page.allItems;
      if (incoming.isEmpty) {
        setState(() => _hasMore = false);
      } else {
        setState(() {
          final existingIds = _items.map((e) => e.id).toSet();
          final unique = incoming.where((e) => !existingIds.contains(e.id));
          _items.addAll(unique);
          _hasMore = page.hasMore;
          _nextPage = page.nextPage ?? (_nextPage + 1);
        });
      }
    } catch (_) {
      // 触底分页失败保持静默，允许再次滑动时重试
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _recordShortHistory(MediaItem item) async {
    try {
      await _db.upsertWatchHistory(
        WatchHistoriesCompanion(
          id: drift.Value('${widget.args.source.id}::${item.id}'),
          sourceId: drift.Value(widget.args.source.id),
          videoId: drift.Value(item.id),
          title: drift.Value(item.title),
          coverUrl: drift.Value(item.cover?.url),
          episodeId: drift.Value(item.id),
          episodeTitle: const drift.Value('短视频'),
          routeIndex: const drift.Value(0),
          positionMs: const drift.Value(0),
          durationMs: drift.Value((item.durationSec ?? 0) * 1000),
          isShortVideo: const drift.Value(true),
          extraJson: drift.Value(jsonEncode(item.toJson())),
          updatedAt: drift.Value(DateTime.now()),
        ),
      );
    } catch (_) {}
  }

  Future<void> _toggleFavorite(MediaItem item) async {
    final added = await _db.toggleFavorite(
      FavoritesCompanion(
        id: drift.Value('${widget.args.source.id}::${item.id}'),
        sourceId: drift.Value(widget.args.source.id),
        videoId: drift.Value(item.id),
        title: drift.Value(item.title),
        coverUrl: drift.Value(item.cover?.url),
        subtitle: drift.Value(item.creatorName ?? item.subtitle),
        score: drift.Value(item.score),
        isShortVideo: const drift.Value(true),
        pinned: const drift.Value(false),
        extraJson: drift.Value(jsonEncode(item.toJson())),
        createdAt: drift.Value(DateTime.now()),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(added ? '已收藏该短视频' : '已取消收藏')),
    );
  }

  Future<void> _triggerDownload(MediaItem item) async {
    final downloader = ref.read(downloadServiceProvider);
    final stream = _resolvedStreams[item.id] ?? await _resolveItemStream(item);
    if (stream == null || stream.url.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未获取到可缓存的流地址')),
        );
      }
      return;
    }
    await downloader.enqueue(
      DownloadRequest(
        sourceId: widget.args.source.id,
        videoId: item.id,
        episodeId: item.id,
        title: item.title,
        episodeTitle: item.creatorName ?? '短视频',
        coverUrl: item.cover?.url,
        stream: stream,
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已加入离线缓存：${item.title}')),
      );
    }
  }

  void _cyclePlaybackSpeed() {
    const speeds = [1.0, 1.5, 2.0, 0.75];
    final current = _playerController.rate;
    var nextIdx = 0;
    for (var i = 0; i < speeds.length; i++) {
      if ((speeds[i] - current).abs() < 0.05) {
        nextIdx = (i + 1) % speeds.length;
        break;
      }
    }
    _playerController.setRate(speeds[nextIdx]);
  }

  void _openShortSettings() {
    final proxy = ref.read(mediaProxyProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PlayerSettingsSheet(
        initial: PlayerSettingsData(
          playbackSpeed: _playerController.rate,
          aspectMode: _playerController.aspectMode,
          skipIntroSec: _playerController.skipIntroSec,
          skipOutroSec: _playerController.skipOutroSec,
          loopPlay: _playerController.loopPlay,
          autoPlayNext: _playerController.autoPlayNext,
          sleepTimer: _playerController.sleepPreset,
          danmakuEnabled: _playerController.danmakuEnabled,
          danmakuOpacity: _playerController.danmakuOpacity,
          danmakuFontSize: _playerController.danmakuFontSize,
          danmakuAreaRatio: _playerController.danmakuAreaRatio,
          availableStreams: _playerController.availableStreams,
          selectedStreamIndex: _playerController.selectedStreamIndex,
          selectedSubtitleIndex: _playerController.selectedSubtitleIndex,
        ),
        onSpeedChanged: _playerController.setRate,
        onAspectChanged: _playerController.setAspectMode,
        onSkipTimesChanged: _playerController.setSkipTimes,
        onLoopChanged: _playerController.setLoopPlay,
        onAutoNextChanged: _playerController.setAutoPlayNext,
        onSleepTimerChanged: _playerController.setSleepTimer,
        onDanmakuChanged: ({enabled, opacity, fontSize, areaRatio}) {
          _playerController.updateDanmakuConfig(
            enabled: enabled,
            opacity: opacity,
            fontSize: fontSize,
            areaRatio: areaRatio,
          );
        },
        onStreamSelected: (idx) =>
            _playerController.switchQuality(idx, proxyServer: proxy),
        onSubtitleSelected: _playerController.selectSubtitle,
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = (d.inSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('短视频流'),
        ),
        body: const Center(
          child: Text('暂无短视频内容', style: TextStyle(color: Colors.white70)),
        ),
      );
    }

    final currentItem = _currentItem!;

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final totalH = constraints.maxHeight;
          final miniHeight = (totalH * 0.32).clamp(180.0, 320.0);

          return Column(
            children: [
              // 顶部视频区：在正常模式下占满全屏，在收起小窗模式下平滑缩放到顶部 32%
              AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                height: _miniTopMode ? miniHeight : totalH,
                width: double.infinity,
                color: Colors.black,
                child: _miniTopMode
                    ? _buildMiniTopPlayer(currentItem)
                    : _buildFullVerticalPager(),
              ),

              // 顶部小窗收起模式下的底部推荐视频网格
              if (_miniTopMode)
                Expanded(
                  child: _buildMiniBottomGrid(currentItem),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFullVerticalPager() {
    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: _items.length,
          onPageChanged: _activateItem,
          itemBuilder: (context, index) {
            final item = _items[index];
            final isCurrent = index == _currentIndex;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (isCurrent)
                  YspPlayerSurface(
                    controller: _playerController,
                    title: item.title,
                    immersiveOnly: true,
                    showBackButton: false,
                    showFullscreenButton: false,
                    onRequestRetry: () => _activateItem(index),
                  )
                else
                  PlayerCoverImage(
                    resource: item.cover,
                    fit: BoxFit.cover,
                  ),
                // 底部渐变文字底衬
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.center,
                        colors: [
                          Color(0xD8000000),
                          Color(0x00000000),
                        ],
                      ),
                    ),
                  ),
                ),
                // 暂停中心大图标提示
                if (isCurrent &&
                    !_playerController.playing &&
                    !_playerController.buffering)
                  IgnorePointer(
                    child: Center(
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 72,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                // 右侧沉浸交互柱 + 底部创作者/标签与进度条
                _buildImmersiveOverlayUi(item),
              ],
            );
          },
        ),
        // 顶部透明导航栏
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                IconButton(
                  tooltip: '返回',
                  color: Colors.white,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    '${widget.args.source.name} · ${_currentIndex + 1}/${_items.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '顶部小窗收起',
                  color: Colors.white,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                  ),
                  onPressed: () => setState(() => _miniTopMode = true),
                  icon: const Icon(Icons.picture_in_picture_alt_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImmersiveOverlayUi(MediaItem item) {
    final downloader = ref.watch(downloadServiceProvider);
    final totalMs = _playerController.duration.inMilliseconds.toDouble();
    final safeMax = totalMs > 0 ? totalMs : 1.0;
    final posMs = _isDraggingProgress
        ? _draggingProgressMs
        : _playerController.position.inMilliseconds
            .toDouble()
            .clamp(0.0, safeMax);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // 左下角创作者、标题与可点击标签
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if ((item.creatorName?.isNotEmpty ?? false) ||
                          (item.creatorId?.isNotEmpty ?? false))
                        GestureDetector(
                          onTap: () {
                            if (item.creatorId == null ||
                                item.creatorId!.isEmpty) {
                              return;
                            }
                            context.push(
                              AppRoutePaths.creator,
                              extra: CreatorRouteArgs(
                                source: widget.args.source,
                                creatorId: item.creatorId!,
                                creatorName: item.creatorName,
                                creatorAvatar: item.creatorAvatar,
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.creatorAvatar != null &&
                                  item.creatorAvatar!.url.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: PlayerCoverImage(
                                      resource: item.creatorAvatar,
                                      borderRadius: BorderRadius.circular(15),
                                      placeholderIcon: Icons.person_rounded,
                                    ),
                                  ),
                                ),
                              Flexible(
                                child: Text(
                                  '@${item.creatorName ?? item.creatorId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              if (item.hasCreatorPage ||
                                  (item.creatorId?.isNotEmpty ?? false))
                                const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: Icon(
                                    Icons.chevron_right_rounded,
                                    color: Colors.white70,
                                    size: 18,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                      if (item.tags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: item.tags.take(5).map((tag) {
                            final rawLabel = (tag.title ?? tag.id).trim();
                            // 避免源数据自带 # 前缀时重复拼接导致双 ## 显示
                            final displayLabel = rawLabel.startsWith('#')
                                ? rawLabel
                                : '#$rawLabel';
                            return InkWell(
                              onTap: () {
                                context.push(
                                  AppRoutePaths.tag,
                                  extra: TagListRouteArgs(
                                    source: widget.args.source,
                                    target: tag,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  displayLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // 右侧交互柱（收藏 / 下载进度环 / 倍速 / 小窗收起 / 投屏设置）
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 收藏
                    StreamBuilder<bool>(
                      stream:
                          _db.watchIsFavorite(widget.args.source.id, item.id),
                      initialData: false,
                      builder: (ctx, snap) {
                        final fav = snap.data ?? false;
                        return _ShortActionButton(
                          icon: fav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          iconColor: fav ? Colors.redAccent : Colors.white,
                          label: fav ? '已收藏' : '收藏',
                          onTap: () => _toggleFavorite(item),
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // 离线缓存（实时绘制进度环）
                    if (item.canDownload) ...[
                      StreamBuilder<List<DownloadTaskRecord>>(
                        stream: downloader.tasksStream,
                        initialData: downloader.currentTasks,
                        builder: (ctx, snap) {
                          final tasks = snap.data ?? const [];
                          DownloadTaskRecord? matched;
                          for (final t in tasks) {
                            if (t.sourceId == widget.args.source.id &&
                                t.videoId == item.id) {
                              matched = t;
                              break;
                            }
                          }
                          return _ShortDownloadButton(
                            task: matched,
                            onTap: () {
                              if (matched == null) {
                                _triggerDownload(item);
                              } else if (matched.status ==
                                  DownloadStatus.failed) {
                                downloader.retry(matched.taskId);
                              } else if (matched.status ==
                                  DownloadStatus.completed) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('该短视频已离线缓存完毕，播放优先走本地'),
                                  ),
                                );
                              } else if (matched.status ==
                                  DownloadStatus.paused) {
                                downloader.resume(matched.taskId);
                              } else {
                                downloader.pause(matched.taskId);
                              }
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                    ],

                    // 倍速切换
                    _ShortActionButton(
                      icon: Icons.speed_rounded,
                      label: '${_playerController.rate}x',
                      onTap: _cyclePlaybackSpeed,
                    ),
                    const SizedBox(height: 14),

                    // 顶部小窗收起
                    _ShortActionButton(
                      icon: Icons.vertical_align_top_rounded,
                      label: '小窗',
                      onTap: () => setState(() => _miniTopMode = true),
                    ),
                    const SizedBox(height: 14),

                    // 投屏
                    _ShortActionButton(
                      icon: Icons.cast_rounded,
                      label: '投屏',
                      onTap: () {
                        final st = _playerController.activeStream;
                        if (st == null || st.url.isEmpty) return;
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => DlnaCastSheet(
                            stream: st,
                            title: item.title,
                            currentPosition: _playerController.position,
                            totalDuration: _playerController.duration,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    IconButton(
                      tooltip: '更多设置',
                      color: Colors.white,
                      onPressed: _openShortSettings,
                      icon: const Icon(Icons.more_horiz_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 底部可拖动极细进度条 + 呼吸式缓冲指示
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isDraggingProgress)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${_formatDuration(Duration(milliseconds: _draggingProgressMs.round()))} / ${_formatDuration(_playerController.duration)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                SizedBox(
                  height: 22,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: _isDraggingProgress ? 4.5 : 2.2,
                      thumbShape: RoundSliderThumbShape(
                        enabledThumbRadius: _isDraggingProgress ? 6 : 3.5,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 12,
                      ),
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: posMs,
                      min: 0.0,
                      max: safeMax,
                      onChangeStart: (v) {
                        setState(() {
                          _isDraggingProgress = true;
                          _draggingProgressMs = v;
                        });
                      },
                      onChanged: (v) {
                        setState(() => _draggingProgressMs = v);
                      },
                      onChangeEnd: (v) {
                        setState(() => _isDraggingProgress = false);
                        _playerController
                            .seek(Duration(milliseconds: v.round()));
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部 32% 小窗播放器视图
  Widget _buildMiniTopPlayer(MediaItem currentItem) {
    return SafeArea(
      bottom: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          YspPlayerSurface(
            controller: _playerController,
            title: currentItem.title,
            showBackButton: true,
            showFullscreenButton: false,
            onBack: () => setState(() => _miniTopMode = false),
            onRequestRetry: () => _activateItem(_currentIndex),
          ),
          Positioned(
            right: 8,
            bottom: 40,
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.black.withValues(alpha: 0.68),
                foregroundColor: Colors.white,
              ),
              onPressed: () => setState(() => _miniTopMode = false),
              icon: const Icon(Icons.open_in_full_rounded, size: 16),
              label: const Text('展开沉浸流', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部小窗模式下，底部展开的同源推荐视频多列网格
  Widget _buildMiniBottomGrid(MediaItem currentItem) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentItem.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '点击下方卡片无缝切换播放（共 ${_items.length} 条）',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _miniTopMode = false),
                  icon: const Icon(Icons.fullscreen_rounded, size: 18),
                  label: const Text('还原'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: _items.length,
              itemBuilder: (ctx, idx) {
                final item = _items[idx];
                final isPlayingThis = idx == _currentIndex;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    _activateItem(idx);
                    if (_pageController.hasClients) {
                      _pageController.jumpToPage(idx);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isPlayingThis
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.3),
                        width: isPlayingThis ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PlayerCoverImage(resource: item.cover),
                              if (isPlayingThis)
                                Container(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  alignment: Alignment.center,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.equalizer_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        '播放中',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (item.durationText != null &&
                                  item.durationText!.isNotEmpty)
                                Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(6),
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
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (item.creatorName != null &&
                                  item.creatorName!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    '@${item.creatorName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _ShortActionButton extends StatelessWidget {
  const _ShortActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 25),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortDownloadButton extends StatelessWidget {
  const _ShortDownloadButton({required this.task, required this.onTap});

  final DownloadTaskRecord? task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (task == null) {
      return _ShortActionButton(
        icon: Icons.download_rounded,
        label: '缓存',
        onTap: onTap,
      );
    }

    if (task!.status == DownloadStatus.completed) {
      return _ShortActionButton(
        icon: Icons.offline_pin_rounded,
        iconColor: Colors.greenAccent,
        label: '已缓存',
        onTap: onTap,
      );
    }

    if (task!.status == DownloadStatus.failed) {
      return _ShortActionButton(
        icon: Icons.error_outline_rounded,
        iconColor: Colors.amberAccent,
        label: '重试',
        onTap: onTap,
      );
    }

    final pct = (task!.progress.clamp(0.0, 1.0) * 100).round();
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: task!.progress > 0 ? task!.progress : null,
                  strokeWidth: 3,
                  backgroundColor: Colors.white24,
                  color: Colors.lightBlueAccent,
                ),
                Text(
                  '$pct%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            task!.status == DownloadStatus.paused ? '已暂停' : '缓存中',
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
