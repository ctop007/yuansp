import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../shared/widgets/media_cover_image.dart';
import '../widgets/dlna_cast_sheet.dart';
import '../widgets/player_cover_image.dart';
import '../widgets/ysp_player_surface.dart';

/// 形态 A：长视频多线路影院详情播放页（支持响应式单/双栏布局、断点续播、多线路选集、批量缓存、追剧收藏与投屏）。
class VideoDetailPlayerPage extends ConsumerStatefulWidget {
  const VideoDetailPlayerPage({super.key, required this.args});

  /// 路由参数。
  final DetailRouteArgs args;

  @override
  ConsumerState<VideoDetailPlayerPage> createState() =>
      _VideoDetailPlayerPageState();
}

class _VideoDetailPlayerPageState extends ConsumerState<VideoDetailPlayerPage> {
  late final YspPlayerController _playerController;
  late final AppDatabase _db;

  bool _loading = true;
  String? _loadError;
  VideoDetail? _detail;
  List<PlayRoute> _routes = const [];
  int _selectedRouteIndex = 0;
  int _selectedEpisodeIndex = 0;
  bool _reverseEpisodeOrder = false;
  bool _summaryExpanded = false;
  bool _resolvingStream = false;

  Timer? _historySaveTimer;
  int _desktopPanelTab = 0; // 0: 选集换源, 1: 详情与推荐

  String get _videoId =>
      _detail?.id.isNotEmpty == true
          ? _detail!.id
          : (widget.args.item?.id.isNotEmpty == true
                ? widget.args.item!.id
                : widget.args.target.id);

  String get _videoTitle =>
      _detail?.title.isNotEmpty == true
          ? _detail!.title
          : (widget.args.item?.title ?? widget.args.target.title ?? '视频详情');

  @override
  void initState() {
    super.initState();
    _db = ref.read(appDatabaseProvider);
    final settings = ref.read(appSettingsProvider).value ?? const AppSettings();
    _playerController = YspPlayerController(
      initialSettings: settings,
      onEpisodeEndAutoNext: _playNextEpisode,
    );
    _loadInitialData();
    _historySaveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _saveWatchHistory(),
    );
  }

  @override
  void dispose() {
    _historySaveTimer?.cancel();
    _saveWatchHistory();
    _playerController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final execService = ref.read(sourceExecutionServiceProvider);
      final detailFuture =
          execService.loadVideoDetail(widget.args.source, widget.args.target);
      final historyFuture =
          _db.getWatchHistory(widget.args.source.id, _videoId);

      final detail = await detailFuture;
      final history = await historyFuture;

      if (!mounted) return;

      // 构造可用线路列表；若源仅返回 item.playStream 而无 routes 则自动补一条默认线路
      var routes = detail.routes;
      if (routes.isEmpty && widget.args.item?.playStream != null) {
        routes = [
          PlayRoute(
            id: 'default',
            name: '默认线路',
            episodes: [
              EpisodeItem(
                id: detail.id.isNotEmpty ? detail.id : _videoId,
                title: '正片',
                stream: widget.args.item!.playStream,
              ),
            ],
          ),
        ];
      }

      var targetRouteIdx = widget.args.initialRouteIndex ?? history?.routeIndex ?? 0;
      if (routes.isEmpty) {
        targetRouteIdx = 0;
      } else {
        targetRouteIdx = targetRouteIdx.clamp(0, routes.length - 1);
      }

      var targetEpIdx = 0;
      final preferredEpId = widget.args.initialEpisodeId ?? history?.episodeId;
      if (routes.isNotEmpty &&
          preferredEpId != null &&
          preferredEpId.isNotEmpty) {
        final eps = routes[targetRouteIdx].episodes;
        final matched = eps.indexWhere((e) => e.id == preferredEpId);
        if (matched >= 0) targetEpIdx = matched;
      }

      final resumeMs = widget.args.initialPositionMs ??
          (history != null &&
                  routes.isNotEmpty &&
                  routes[targetRouteIdx].episodes.isNotEmpty &&
                  routes[targetRouteIdx].episodes[targetEpIdx].id ==
                      history.episodeId
              ? history.positionMs
              : 0);

      setState(() {
        _detail = detail;
        _routes = routes;
        _selectedRouteIndex = targetRouteIdx;
        _selectedEpisodeIndex = targetEpIdx;
        _loading = false;
      });

      if (routes.isNotEmpty && routes[targetRouteIdx].episodes.isNotEmpty) {
        await _playEpisode(
          routeIndex: targetRouteIdx,
          episodeIndex: targetEpIdx,
          initialPositionMs: resumeMs,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e is YspException ? e.userMessage : '加载详情失败：$e';
      });
    }
  }

  EpisodeItem? get _currentEpisode {
    if (_routes.isEmpty) return null;
    final route = _routes[_selectedRouteIndex.clamp(0, _routes.length - 1)];
    if (route.episodes.isEmpty) return null;
    return route.episodes[
        _selectedEpisodeIndex.clamp(0, route.episodes.length - 1)];
  }

  bool get _hasNextEpisode {
    if (_routes.isEmpty) return false;
    final eps = _routes[_selectedRouteIndex].episodes;
    return _selectedEpisodeIndex + 1 < eps.length;
  }

  void _playNextEpisode() {
    if (!_hasNextEpisode) return;
    _playEpisode(
      routeIndex: _selectedRouteIndex,
      episodeIndex: _selectedEpisodeIndex + 1,
    );
  }

  Future<void> _playEpisode({
    required int routeIndex,
    required int episodeIndex,
    int initialPositionMs = 0,
  }) async {
    if (routeIndex < 0 || routeIndex >= _routes.length) return;
    final eps = _routes[routeIndex].episodes;
    if (episodeIndex < 0 || episodeIndex >= eps.length) return;

    await _saveWatchHistory();

    final episode = eps[episodeIndex];
    setState(() {
      _selectedRouteIndex = routeIndex;
      _selectedEpisodeIndex = episodeIndex;
      _resolvingStream = true;
    });

    try {
      final execService = ref.read(sourceExecutionServiceProvider);
      final settings =
          ref.read(appSettingsProvider).value ?? const AppSettings();
      final proxy = ref.read(mediaProxyProvider);
      final downloader = ref.read(downloadServiceProvider);

      final stream = await execService.resolvePlayStream(
        widget.args.source,
        episodeId: episode.id,
        existing: episode.stream,
      );

      // 尝试拉取配套弹幕
      final danmakuUrl = stream.danmakuUrl ?? _detail?.danmakuUrl;
      var danmaku = const <DanmakuItem>[];
      if (danmakuUrl != null && danmakuUrl.trim().isNotEmpty) {
        try {
          danmaku = await execService.loadDanmaku(
            widget.args.source,
            danmakuUrl,
          );
        } catch (_) {
          // 弹幕接口失败不阻断正文播放
        }
      }

      if (!mounted) return;
      setState(() => _resolvingStream = false);

      await _playerController.openStream(
        stream,
        danmaku: danmaku,
        initialPositionMs: initialPositionMs,
        sourceId: widget.args.source.id,
        videoId: _videoId,
        episodeId: episode.id,
        preferOfflineCache: settings.autoUseOfflineCache,
        proxyServer: proxy,
        downloadService: downloader,
      );
      await _saveWatchHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() => _resolvingStream = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is YspException ? e.userMessage : '解析播放地址失败：$e',
          ),
        ),
      );
    }
  }

  Future<void> _saveWatchHistory() async {
    final ep = _currentEpisode;
    final cover = _detail?.cover ?? widget.args.item?.cover;
    final itemPayload = widget.args.item ??
        MediaItem(
          id: _videoId,
          sourceId: widget.args.source.id,
          title: _videoTitle,
          cover: cover,
          score: _detail?.score,
          subtitle: _detail?.remarks,
          detailTarget: widget.args.target,
        );

    try {
      await _db.upsertWatchHistory(
        WatchHistoriesCompanion(
          id: drift.Value('${widget.args.source.id}::$_videoId'),
          sourceId: drift.Value(widget.args.source.id),
          videoId: drift.Value(_videoId),
          title: drift.Value(_videoTitle),
          coverUrl: drift.Value(MediaCoverImage.encodeResource(cover)),
          episodeId: drift.Value(ep?.id ?? ''),
          episodeTitle: drift.Value(ep?.title ?? ''),
          routeIndex: drift.Value(_selectedRouteIndex),
          positionMs: drift.Value(_playerController.position.inMilliseconds),
          durationMs: drift.Value(_playerController.duration.inMilliseconds),
          isShortVideo: const drift.Value(false),
          extraJson: drift.Value(jsonEncode(itemPayload.toJson())),
          updatedAt: drift.Value(DateTime.now()),
        ),
      );
    } catch (_) {
      // 忽略页面销毁后数据库异步关闭引发的竞态
    }
  }

  Future<void> _toggleFavorite() async {
    final cover = _detail?.cover ?? widget.args.item?.cover;
    final itemPayload = widget.args.item ??
        MediaItem(
          id: _videoId,
          sourceId: widget.args.source.id,
          title: _videoTitle,
          cover: cover,
          score: _detail?.score,
          subtitle: _detail?.remarks,
          detailTarget: widget.args.target,
        );

    final added = await _db.toggleFavorite(
      FavoritesCompanion(
        id: drift.Value('${widget.args.source.id}::$_videoId'),
        sourceId: drift.Value(widget.args.source.id),
        videoId: drift.Value(_videoId),
        title: drift.Value(_videoTitle),
        coverUrl: drift.Value(MediaCoverImage.encodeResource(cover)),
        subtitle: drift.Value(_detail?.remarks ?? widget.args.item?.subtitle),
        score: drift.Value(_detail?.score ?? widget.args.item?.score),
        isShortVideo: const drift.Value(false),
        pinned: const drift.Value(false),
        extraJson: drift.Value(jsonEncode(itemPayload.toJson())),
        createdAt: drift.Value(DateTime.now()),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(added ? '已加入收藏书架' : '已从收藏移除')),
    );
  }

  void _openAllEpisodesModal() {
    if (_routes.isEmpty) return;
    final eps = _routes[_selectedRouteIndex].episodes;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    '全部选集（${eps.length}集）',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _reverseEpisodeOrder ? '切换正序' : '切换倒序',
                    onPressed: () {
                      setState(
                        () => _reverseEpisodeOrder = !_reverseEpisodeOrder,
                      );
                      Navigator.of(ctx).pop();
                      _openAllEpisodesModal();
                    },
                    icon: const Icon(Icons.swap_vert_rounded),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: GridView.builder(
                  controller: scrollController,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 120,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.35,
                  ),
                  itemCount: eps.length,
                  itemBuilder: (ctx, idx) {
                    final realIdx =
                        _reverseEpisodeOrder ? (eps.length - 1 - idx) : idx;
                    final ep = eps[realIdx];
                    final selected = realIdx == _selectedEpisodeIndex;
                    return _EpisodeGridButton(
                      label: ep.title,
                      selected: selected,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _playEpisode(
                          routeIndex: _selectedRouteIndex,
                          episodeIndex: realIdx,
                        );
                      },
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

  void _openBatchDownloadSheet() {
    if (_routes.isEmpty) return;
    final eps = _routes[_selectedRouteIndex].episodes;
    if (eps.isEmpty) return;

    final selectedIndices = <int>{_selectedEpisodeIndex};
    var submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final downloader = ref.read(downloadServiceProvider);
          return DraggableScrollableSheet(
            initialChildSize: 0.68,
            minChildSize: 0.4,
            maxChildSize: 0.92,
            expand: false,
            builder: (ctx, scrollController) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.download_for_offline_outlined),
                      const SizedBox(width: 8),
                      Text(
                        '批量离线缓存（${_routes[_selectedRouteIndex].name}）',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            if (selectedIndices.length == eps.length) {
                              selectedIndices.clear();
                            } else {
                              selectedIndices.addAll(
                                List.generate(eps.length, (i) => i),
                              );
                            }
                          });
                        },
                        child: Text(
                          selectedIndices.length == eps.length ? '取消全选' : '全选',
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollController,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 120,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.3,
                      ),
                      itemCount: eps.length,
                      itemBuilder: (ctx, idx) {
                        final ep = eps[idx];
                        final checked = selectedIndices.contains(idx);
                        final cached = downloader.getCompletedLocalPath(
                              widget.args.source.id,
                              _videoId,
                              episodeId: ep.id,
                            ) !=
                            null;
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            setModalState(() {
                              if (checked) {
                                selectedIndices.remove(idx);
                              } else {
                                selectedIndices.add(idx);
                              }
                            });
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: checked
                                  ? Theme.of(ctx).colorScheme.primaryContainer
                                  : Theme.of(ctx)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: checked
                                    ? Theme.of(ctx).colorScheme.primary
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (cached)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 4),
                                    child: Icon(
                                      Icons.check_circle,
                                      size: 13,
                                      color: Colors.green,
                                    ),
                                  ),
                                Flexible(
                                  child: Text(
                                    ep.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: checked
                                          ? FontWeight.w700
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: (selectedIndices.isEmpty || submitting)
                          ? null
                          : () async {
                              setModalState(() => submitting = true);
                              final execService =
                                  ref.read(sourceExecutionServiceProvider);
                              final coverUrl = MediaCoverImage.encodeResource(
                                _detail?.cover ?? widget.args.item?.cover,
                              );
                              var count = 0;
                              final sorted = selectedIndices.toList()..sort();
                              for (final idx in sorted) {
                                final ep = eps[idx];
                                try {
                                  final stream = await execService
                                      .resolvePlayStream(
                                    widget.args.source,
                                    episodeId: ep.id,
                                    existing: ep.stream,
                                  );
                                  if (stream.url.isEmpty) continue;
                                  await downloader.enqueue(
                                    DownloadRequest(
                                      sourceId: widget.args.source.id,
                                      videoId: _videoId,
                                      episodeId: ep.id,
                                      title: _videoTitle,
                                      episodeTitle: ep.title,
                                      coverUrl: coverUrl,
                                      stream: stream,
                                    ),
                                  );
                                  count++;
                                } catch (_) {
                                  // 跳过单集解析失败，尽量完成其余集入队
                                }
                              }
                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('已添加 $count 个剧集至离线缓存队列'),
                                  ),
                                );
                              }
                            },
                      icon: submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded),
                      label: Text('开始离线缓存（已选 ${selectedIndices.length} 集）'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openCastDialog() {
    final stream = _playerController.activeStream;
    if (stream == null || stream.url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请等待当前剧集解析完成后再投屏')),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DlnaCastSheet(
        stream: stream,
        title: '$_videoTitle ${_currentEpisode?.title ?? ''}'.trim(),
        currentPosition: _playerController.position,
        totalDuration: _playerController.duration,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      backgroundColor: isWide ? theme.colorScheme.surface : null,
      body: isWide
          ? _buildWideCinemaLayout(theme)
          : _buildMobilePortraitLayout(theme),
    );
  }

  Widget _buildPlayerBox({required bool showBackButton}) {
    return Stack(
      children: [
        YspPlayerSurface(
          controller: _playerController,
          title: _videoTitle,
          subtitle: _currentEpisode?.title,
          showBackButton: showBackButton,
          hasNextEpisode: _hasNextEpisode,
          onNextEpisode: _playNextEpisode,
          onOpenEpisodeDrawer: _openAllEpisodesModal,
          onRequestRetry: () => _playEpisode(
            routeIndex: _selectedRouteIndex,
            episodeIndex: _selectedEpisodeIndex,
          ),
        ),
        if (_resolvingStream)
          Container(
            color: Colors.black54,
            alignment: Alignment.center,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(height: 10),
                Text(
                  '正在解析高速流媒体地址...',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 窄屏（< 840dp）上下布局：16:9 影院播放器 + 可滚动详情与线路选集
  Widget _buildMobilePortraitLayout(ThemeData theme) {
    return Column(
      children: [
        Container(
          color: Colors.black,
          child: SafeArea(
            bottom: false,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _buildPlayerBox(showBackButton: true),
            ),
          ),
        ),
        Expanded(
          child: _buildDetailsBody(theme, isWide: false),
        ),
      ],
    );
  }

  /// 宽屏（>= 840dp）左 64% 影院大屏 + 右 36% 选集/详情双栏抽屉布局
  Widget _buildWideCinemaLayout(ThemeData theme) {
    return SafeArea(
      child: Row(
        children: [
          Expanded(
            flex: 64,
            child: Container(
              color: Colors.black,
              child: Column(
                children: [
                  Expanded(
                    child: _buildPlayerBox(showBackButton: true),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 36,
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  left: BorderSide(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.view_module_rounded, size: 18),
                          label: Text('选集与换源'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: Icon(Icons.info_outline_rounded, size: 18),
                          label: Text('影片详情与推荐'),
                        ),
                      ],
                      selected: {_desktopPanelTab},
                      onSelectionChanged: (set) {
                        setState(() => _desktopPanelTab = set.first);
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _desktopPanelTab == 0
                        ? _buildWideEpisodesPanel(theme)
                        : _buildDetailsBody(theme, isWide: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideEpisodesPanel(ThemeData theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return _buildLoadErrorCard(theme);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildActionBar(theme),
        const SizedBox(height: 16),
        _buildRoutesAndEpisodesSection(theme, isCompactDrawer: true),
      ],
    );
  }

  Widget _buildDetailsBody(ThemeData theme, {required bool isWide}) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(child: _buildLoadErrorCard(theme));
    }

    final detail = _detail;
    final cover = detail?.cover ?? widget.args.item?.cover;
    final summaryText = detail?.summary.isNotEmpty == true
        ? detail!.summary
        : (widget.args.item?.summary ?? '暂无剧情简介');

    return RefreshIndicator(
      onRefresh: _loadInitialData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // 标题与封面摘要卡片
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cover != null && cover.url.isNotEmpty) ...[
                SizedBox(
                  width: 82,
                  height: 114,
                  child: PlayerCoverImage(
                    resource: cover,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _videoTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (detail?.score != null && detail!.score!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  detail.score!,
                                  style: const TextStyle(
                                    color: Colors.amber,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (detail?.year != null && detail!.year!.isNotEmpty)
                          _MetaBadge(label: detail.year!),
                        if (detail?.region != null &&
                            detail!.region!.isNotEmpty)
                          _MetaBadge(label: detail.region!),
                        if (detail?.remarks != null &&
                            detail!.remarks!.isNotEmpty)
                          _MetaBadge(
                            label: detail.remarks!,
                            highlight: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '源：${widget.args.source.name}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          if (!isWide) ...[
            _buildActionBar(theme),
            const SizedBox(height: 16),
            _buildRoutesAndEpisodesSection(theme, isCompactDrawer: false),
            const SizedBox(height: 16),
          ],

          // 类型标签（点击跳转二级标签列表）
          if (detail != null && detail.tags.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: detail.tags.map((tag) {
                return ActionChip(
                  label: Text(tag, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    context.push(
                      AppRoutePaths.tag,
                      extra: TagListRouteArgs(
                        source: widget.args.source,
                        target: PageTarget(type: 'tag', id: tag, title: tag),
                      ),
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          // 演职员信息
          if (detail != null &&
              (detail.directors.isNotEmpty || detail.actors.isNotEmpty)) ...[
            if (detail.directors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '导演：${detail.directors.join(' / ')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (detail.actors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '主演：${detail.actors.join(' / ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],

          // 剧情简介可展开卡片
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '剧情简介',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () =>
                          setState(() => _summaryExpanded = !_summaryExpanded),
                      child: Text(
                        _summaryExpanded ? '收起' : '展开全部',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  summaryText,
                  maxLines: _summaryExpanded ? 40 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.48),
                ),
              ],
            ),
          ),

          // 相关推荐视频
          if (detail != null && detail.recommendations.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              '相关推荐',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isWide ? 2 : 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                childAspectRatio: 0.62,
              ),
              itemCount: detail.recommendations.length,
              itemBuilder: (ctx, idx) {
                final rec = detail.recommendations[idx];
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    final target = rec.detailTarget ??
                        PageTarget(
                          type: 'detail',
                          id: rec.id,
                          title: rec.title,
                        );
                    context.push(
                      AppRoutePaths.detail,
                      extra: DetailRouteArgs(
                        source: widget.args.source,
                        target: target,
                        item: rec,
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            PlayerCoverImage(
                              resource: rec.cover,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            if (rec.score != null && rec.score!.isNotEmpty)
                              Positioned(
                                right: 5,
                                bottom: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    rec.score!,
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        rec.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionBar(ThemeData theme) {
    final originUrl = _detail?.originUrl;
    return StreamBuilder<bool>(
      stream: _db.watchIsFavorite(widget.args.source.id, _videoId),
      initialData: false,
      builder: (context, snap) {
        final isFav = snap.data ?? false;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _toggleFavorite,
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? Colors.redAccent : null,
                size: 18,
              ),
              label: Text(isFav ? '已收藏' : '追剧收藏'),
            ),
            if (widget.args.item?.canDownload ?? true)
              OutlinedButton.icon(
                onPressed: _routes.isEmpty ? null : _openBatchDownloadSheet,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('离线缓存'),
              ),
            OutlinedButton.icon(
              onPressed: _openCastDialog,
              icon: const Icon(Icons.cast_rounded, size: 18),
              label: const Text('投屏'),
            ),
            if (originUrl != null && originUrl.trim().isNotEmpty)
              PopupMenuButton<String>(
                tooltip: '来源站点操作',
                onSelected: (action) async {
                  if (action == 'copy') {
                    await Clipboard.setData(ClipboardData(text: originUrl));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已复制来源网页链接')),
                      );
                    }
                  } else if (action == 'open') {
                    final uri = Uri.tryParse(originUrl);
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'copy',
                    child: Text('复制源站链接（${_detail?.originName ?? '网页'}）'),
                  ),
                  const PopupMenuItem(
                    value: 'open',
                    child: Text('浏览器打开来源页'),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.public_rounded, size: 17),
                      SizedBox(width: 6),
                      Text('源站', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRoutesAndEpisodesSection(
    ThemeData theme, {
    required bool isCompactDrawer,
  }) {
    if (_routes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text('该影片暂未返回可用播放线路'),
      );
    }

    final currentRoute = _routes[_selectedRouteIndex.clamp(0, _routes.length - 1)];
    final eps = currentRoute.episodes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 线路切换 Tabs
        if (_routes.length > 1)
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _routes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final r = _routes[idx];
                final selected = idx == _selectedRouteIndex;
                return ChoiceChip(
                  label: Text('${r.name} (${r.episodes.length})'),
                  selected: selected,
                  onSelected: (_) {
                    final targetEp = _selectedEpisodeIndex
                        .clamp(0, (r.episodes.length - 1).clamp(0, 9999));
                    _playEpisode(routeIndex: idx, episodeIndex: targetEp);
                  },
                );
              },
            ),
          ),
        if (_routes.length > 1) const SizedBox(height: 12),

        Row(
          children: [
            Text(
              '选集播放（${eps.length}集）',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: _reverseEpisodeOrder ? '切换正序' : '切换倒序',
              onPressed: () {
                setState(() => _reverseEpisodeOrder = !_reverseEpisodeOrder);
              },
              icon: Icon(
                _reverseEpisodeOrder
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 18,
              ),
            ),
            if (!isCompactDrawer)
              TextButton.icon(
                onPressed: _openAllEpisodesModal,
                icon: const Icon(Icons.grid_view_rounded, size: 16),
                label: const Text('展开全部'),
              ),
          ],
        ),
        const SizedBox(height: 8),

        if (isCompactDrawer)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 120,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.35,
            ),
            itemCount: eps.length,
            itemBuilder: (ctx, idx) {
              final realIdx =
                  _reverseEpisodeOrder ? (eps.length - 1 - idx) : idx;
              final ep = eps[realIdx];
              return _EpisodeGridButton(
                label: ep.title,
                selected: realIdx == _selectedEpisodeIndex,
                onTap: () => _playEpisode(
                  routeIndex: _selectedRouteIndex,
                  episodeIndex: realIdx,
                ),
              );
            },
          )
        else
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: eps.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final realIdx =
                    _reverseEpisodeOrder ? (eps.length - 1 - idx) : idx;
                final ep = eps[realIdx];
                return ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 74, maxWidth: 150),
                  child: _EpisodeGridButton(
                    label: ep.title,
                    selected: realIdx == _selectedEpisodeIndex,
                    onTap: () => _playEpisode(
                      routeIndex: _selectedRouteIndex,
                      episodeIndex: realIdx,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildLoadErrorCard(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 46,
            color: theme.colorScheme.error,
          ),
          const SizedBox(height: 10),
          Text(
            _loadError ?? '加载失败',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadInitialData,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('重试加载'),
          ),
        ],
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: highlight
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: highlight
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _EpisodeGridButton extends StatelessWidget {
  const _EpisodeGridButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primary
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.equalizer_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
