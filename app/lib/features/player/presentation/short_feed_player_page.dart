import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_engine/ysp_engine.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../widgets/dlna_cast_sheet.dart';
import '../widgets/player_cover_image.dart';
import '../widgets/player_settings_sheet.dart';
import '../widgets/ysp_player_surface.dart';

/// 抖音式全屏竖滑短视频沉浸播放页。
///
/// 同时承接“本地设备视频连刷”与“解析源短视频/多集短剧连刷”：
/// - 多集短剧进入时自动拉取选集列表，右侧栏原生弹出毛玻璃选集抽屉，播完无缝连播下一集；
/// - 支持双击红心收藏动画、长按倍速快进、画面自适应/铺满切换、离线缓存与 DLNA 投屏。
class ShortFeedPlayerPage extends ConsumerStatefulWidget {
  const ShortFeedPlayerPage({super.key, required this.args});

  /// 短视频流路由参数。
  final ShortFeedRouteArgs args;

  @override
  ConsumerState<ShortFeedPlayerPage> createState() =>
      _ShortFeedPlayerPageState();
}

class _ShortFeedPlayerPageState extends ConsumerState<ShortFeedPlayerPage> {
  static const SourceManifest _localFallbackSource = SourceManifest(
    id: 'local.device',
    name: '本地视频',
    version: '1.0.0',
    engineType: SourceEngineType.catalog,
  );

  late final PageController _pageController;
  late final YspPlayerController _playerController;
  late final AppDatabase _db;

  late List<MediaItem> _items;
  late int _currentIndex;
  final Map<String, PlayableStream> _resolvedStreams = {};
  final Map<String, VideoDetail> _detailCache = {};
  final Map<String, int> _selectedEpIndex = {};

  bool _miniTopMode = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _resolvingCurrent = false;
  int _nextPage = 2;

  bool _isDraggingProgress = false;
  double _draggingProgressMs = 0.0;

  // 双击屏幕红心点赞浮层动画标志
  bool _showDoubleTapHeart = false;
  Timer? _heartTimer;
  Timer? _historyFlushTimer;

  SourceManifest get _effectiveSource =>
      widget.args.source ?? _localFallbackSource;

  bool get _isLocal => widget.args.isLocalFeed;

  @override
  void initState() {
    super.initState();
    _db = ref.read(appDatabaseProvider);
    _items = List<MediaItem>.from(widget.args.items);
    _currentIndex = _items.isEmpty
        ? 0
        : widget.args.initialIndex.clamp(0, _items.length - 1);
    _hasMore = !_isLocal && widget.args.moreTarget != null;
    _pageController = PageController(initialPage: _currentIndex);

    final settings = ref.read(appSettingsProvider).value ?? const AppSettings();
    _playerController = YspPlayerController(
      initialSettings: settings,
      onEpisodeEndAutoNext: _handleEpisodeEnded,
    )
      ..setAspectMode(
        settings.preferShortCoverFit
            ? PlayerAspectMode.cover
            : PlayerAspectMode.contain,
      )
      ..setLoopPlay(true);

    _playerController.addListener(_onPlayerTick);
    _historyFlushTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _saveCurrentProgressSilently(),
    );

    if (_items.isNotEmpty) {
      _activateItem(
        _currentIndex,
        initialSeekMs: widget.args.initialPositionMs,
      );
    }
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _historyFlushTimer?.cancel();
    _saveCurrentProgressSilently();
    _playerController.removeListener(_onPlayerTick);
    _pageController.dispose();
    _playerController.dispose();
    super.dispose();
  }

  void _onPlayerTick() {
    if (mounted) setState(() {});
  }

  MediaItem? get _currentItem => _items.isNotEmpty
      ? _items[_currentIndex.clamp(0, _items.length - 1)]
      : null;

  List<EpisodeItem> _episodesFor(MediaItem item) {
    final detail = _detailCache[item.id];
    if (detail == null || detail.routes.isEmpty) return const [];
    return detail.routes.first.episodes;
  }

  int _activeEpIdxFor(MediaItem item, List<EpisodeItem> eps) {
    if (eps.isEmpty) return 0;
    return (_selectedEpIndex[item.id] ?? 0).clamp(0, eps.length - 1);
  }

  void _handleEpisodeEnded() {
    final item = _currentItem;
    if (item == null) return;
    final eps = _episodesFor(item);
    final epIdx = _activeEpIdxFor(item, eps);
    // 多集短剧未到最后一集时，自动连播下一集
    if (eps.length > 1 && epIdx + 1 < eps.length) {
      _switchEpisode(item, epIdx + 1);
      return;
    }
    if (_currentIndex + 1 < _items.length) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<(PlayableStream?, String episodeId, String episodeTitle)>
      _resolveItemStream(MediaItem item, {int? episodeIndex}) async {
    if (_isLocal) {
      final localPath = (item.playStream?.url.trim().isNotEmpty ?? false)
          ? item.playStream!.url.trim()
          : ((item.cover?.url.trim().isNotEmpty ?? false)
              ? item.cover!.url.trim()
              : (item.detailTarget?.id ?? item.id));
      final localStream = item.playStream ?? PlayableStream(url: localPath);
      return (localStream, localPath, '本地视频');
    }

    final execService = ref.read(sourceExecutionServiceProvider);

    // 1. 已显式携带播放流地址的直出短视频
    if (item.playStream != null && item.playStream!.url.isNotEmpty) {
      final cacheKey = '${item.id}::0';
      if (_resolvedStreams.containsKey(cacheKey)) {
        return (_resolvedStreams[cacheKey], item.id, '正片');
      }
      final resolved = await execService.resolvePlayStream(
        _effectiveSource,
        episodeId: item.id,
        existing: item.playStream,
      );
      _resolvedStreams[cacheKey] = resolved;
      return (resolved, item.id, '正片');
    }

    // 2. 带有详情锚点的作品/短剧：自动拉取剧集列表并解析对应集数的可播流
    var detail = _detailCache[item.id];
    if (detail == null) {
      final target = item.detailTarget ??
          PageTarget(type: 'detail', id: item.id, title: item.title);
      detail = await execService.loadVideoDetail(_effectiveSource, target);
      _detailCache[item.id] = detail;
    }

    final eps = detail.routes.isNotEmpty
        ? detail.routes.first.episodes
        : const <EpisodeItem>[];
    if (eps.isEmpty) {
      final fallback = await execService.resolvePlayStream(
        _effectiveSource,
        episodeId: item.id,
      );
      return (fallback, item.id, '正片');
    }

    final chosenIdx =
        (episodeIndex ?? _selectedEpIndex[item.id] ?? 0).clamp(0, eps.length - 1);
    _selectedEpIndex[item.id] = chosenIdx;
    final ep = eps[chosenIdx];

    final cacheKey = '${item.id}::${ep.id}';
    final cached = _resolvedStreams[cacheKey];
    if (cached != null && cached.url.isNotEmpty) {
      return (cached, ep.id, ep.title);
    }

    final resolved = await execService.resolvePlayStream(
      _effectiveSource,
      episodeId: ep.id,
      existing: ep.stream,
    );
    _resolvedStreams[cacheKey] = resolved;
    return (resolved, ep.id, ep.title);
  }

  Future<void> _activateItem(int index, {int initialSeekMs = 0}) async {
    if (index < 0 || index >= _items.length) return;
    final item = _items[index];

    setState(() {
      _currentIndex = index;
      _resolvingCurrent = true;
    });

    if (index + 1 < _items.length) {
      _preResolveNext(_items[index + 1]);
    }
    if (!_isLocal &&
        index >= _items.length - 2 &&
        _hasMore &&
        !_loadingMore) {
      _loadMoreItems();
    }

    try {
      final (stream, epId, epTitle) = await _resolveItemStream(item);
      if (!mounted || _currentIndex != index) return;

      final eps = _episodesFor(item);
      // 多集短剧自动关闭单集循环以开启自然连播；单支短视频默认单条循环
      _playerController.setLoopPlay(eps.length <= 1);

      setState(() => _resolvingCurrent = false);

      if (stream == null || stream.url.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('暂未解析到可播放的媒体流地址')),
        );
        return;
      }

      await _playResolvedStream(
        item: item,
        stream: stream,
        episodeId: epId,
        episodeTitle: epTitle,
        initialSeekMs: initialSeekMs,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _resolvingCurrent = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is YspException ? e.userMessage : '加载视频失败：$e'),
        ),
      );
    }
  }

  Future<void> _switchEpisode(MediaItem item, int epIndex) async {
    setState(() {
      _selectedEpIndex[item.id] = epIndex;
      _resolvingCurrent = true;
    });
    try {
      final (stream, epId, epTitle) = await _resolveItemStream(
        item,
        episodeIndex: epIndex,
      );
      if (!mounted || _currentItem?.id != item.id) return;
      setState(() => _resolvingCurrent = false);
      if (stream == null || stream.url.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('该集暂未解析到有效播放流')),
        );
        return;
      }
      await _playResolvedStream(
        item: item,
        stream: stream,
        episodeId: epId,
        episodeTitle: epTitle,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _resolvingCurrent = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is YspException ? e.userMessage : '切换选集失败：$e'),
        ),
      );
    }
  }

  Future<void> _playResolvedStream({
    required MediaItem item,
    required PlayableStream stream,
    required String episodeId,
    required String episodeTitle,
    int initialSeekMs = 0,
  }) async {
    final settings = ref.read(appSettingsProvider).value ?? const AppSettings();
    final proxy = ref.read(mediaProxyProvider);
    final downloader = ref.read(downloadServiceProvider);

    var danmaku = const <DanmakuItem>[];
    if (!_isLocal && stream.danmakuUrl != null && stream.danmakuUrl!.isNotEmpty) {
      try {
        danmaku = await ref
            .read(sourceExecutionServiceProvider)
            .loadDanmaku(_effectiveSource, stream.danmakuUrl!);
      } catch (_) {}
    }

    if (!mounted || _currentItem?.id != item.id) return;
    await _playerController.openStream(
      stream,
      danmaku: danmaku,
      initialPositionMs: initialSeekMs,
      sourceId: _effectiveSource.id,
      videoId: item.id,
      episodeId: episodeId,
      preferOfflineCache: !_isLocal && settings.autoUseOfflineCache,
      proxyServer: _isLocal ? null : proxy,
      downloadService: _isLocal ? null : downloader,
    );

    await _recordShortHistory(
      item,
      episodeId: episodeId,
      episodeTitle: episodeTitle,
      positionMs: initialSeekMs,
    );
  }

  void _preResolveNext(MediaItem nextItem) {
    if (_isLocal || nextItem.playStream == null) return;
    _resolveItemStream(nextItem).catchError((_) => (null, '', ''));
  }

  Future<void> _loadMoreItems() async {
    final target = widget.args.moreTarget;
    if (_isLocal || target == null || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(sourceExecutionServiceProvider)
          .loadSectionPage(_effectiveSource, target, page: _nextPage);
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
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _recordShortHistory(
    MediaItem item, {
    required String episodeId,
    required String episodeTitle,
    int positionMs = 0,
  }) async {
    try {
      final durationMs = _playerController.duration.inMilliseconds > 0
          ? _playerController.duration.inMilliseconds
          : (item.durationSec ?? 0) * 1000;
      await _db.upsertWatchHistory(
        WatchHistoriesCompanion(
          id: drift.Value('${_effectiveSource.id}::${item.id}'),
          sourceId: drift.Value(_effectiveSource.id),
          videoId: drift.Value(item.id),
          title: drift.Value(item.title),
          coverUrl: drift.Value(item.cover?.url),
          episodeId: drift.Value(episodeId),
          episodeTitle: drift.Value(episodeTitle),
          routeIndex: const drift.Value(0),
          positionMs: drift.Value(positionMs),
          durationMs: drift.Value(durationMs),
          isShortVideo: const drift.Value(true),
          extraJson: drift.Value(jsonEncode(item.toJson())),
          updatedAt: drift.Value(DateTime.now()),
        ),
      );
    } catch (_) {}
  }

  void _saveCurrentProgressSilently() {
    final item = _currentItem;
    if (item == null) return;
    final posMs = _playerController.position.inMilliseconds;
    if (posMs <= 0) return;
    final eps = _episodesFor(item);
    final epIdx = _activeEpIdxFor(item, eps);
    final epId = eps.isNotEmpty
        ? eps[epIdx].id
        : (_isLocal ? (item.cover?.url ?? item.id) : item.id);
    final epTitle = eps.isNotEmpty
        ? eps[epIdx].title
        : (_isLocal ? '本地视频' : '短视频');
    _recordShortHistory(
      item,
      episodeId: epId,
      episodeTitle: epTitle,
      positionMs: posMs,
    );
  }

  Future<void> _handleDoubleTapFavorite(MediaItem item) async {
    _heartTimer?.cancel();
    setState(() => _showDoubleTapHeart = true);
    _heartTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showDoubleTapHeart = false);
    });
    final alreadyFav =
        await _db.watchIsFavorite(_effectiveSource.id, item.id).first;
    if (!alreadyFav) {
      await _toggleFavorite(item, silent: true);
    }
  }

  Future<void> _toggleFavorite(MediaItem item, {bool silent = false}) async {
    final added = await _db.toggleFavorite(
      FavoritesCompanion(
        id: drift.Value('${_effectiveSource.id}::${item.id}'),
        sourceId: drift.Value(_effectiveSource.id),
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
    if (!mounted || silent) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 86),
        content: Text(added ? '已添加到收藏' : '已取消收藏'),
      ),
    );
  }

  Future<void> _triggerDownload(MediaItem item) async {
    if (_isLocal) return;
    final downloader = ref.read(downloadServiceProvider);
    final (stream, epId, epTitle) = await _resolveItemStream(item);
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
        sourceId: _effectiveSource.id,
        videoId: item.id,
        episodeId: epId,
        title: item.title,
        episodeTitle: epTitle,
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

  void _toggleCoverFit() {
    final next = _playerController.aspectMode == PlayerAspectMode.cover
        ? PlayerAspectMode.contain
        : PlayerAspectMode.cover;
    _playerController.setAspectMode(next);
  }

  void _openEpisodesDrawer(MediaItem item, List<EpisodeItem> eps) {
    final activeIdx = _activeEpIdxFor(item, eps);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.62,
        ),
        decoration: const BoxDecoration(
          color: Color(0xF014151A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '选集播放 · 共 ${eps.length} 集',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      color: Colors.white70,
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              Flexible(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.1,
                  ),
                  itemCount: eps.length,
                  itemBuilder: (c, idx) {
                    final ep = eps[idx];
                    final selected = idx == activeIdx;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.pop(ctx);
                        _switchEpisode(item, idx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          ep.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? Colors.black : Colors.white,
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ),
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
          title: Text(_effectiveSource.name),
        ),
        body: const Center(
          child: Text('暂无可播放视频', style: TextStyle(color: Colors.white70)),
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
                    onImmersiveDoubleTap: () => _handleDoubleTapFavorite(item),
                    onRequestRetry: () => _activateItem(index),
                  )
                else if (!_isLocal)
                  PlayerCoverImage(
                    resource: item.cover,
                    fit: BoxFit.cover,
                  )
                else
                  Container(color: Colors.black),

                // 底部透明渐隐保护层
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

                // 解析缓冲中或暂停图标提示
                if (isCurrent && _resolvingCurrent)
                  const IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  )
                else if (isCurrent &&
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

                // 双击红心大图标动画
                if (isCurrent)
                  IgnorePointer(
                    child: Center(
                      child: AnimatedScale(
                        scale: _showDoubleTapHeart ? 1.15 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.elasticOut,
                        child: AnimatedOpacity(
                          opacity: _showDoubleTapHeart ? 0.95 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: AppTheme.accentCoral,
                            size: 92,
                          ),
                        ),
                      ),
                    ),
                  ),

                // 右侧交互柱 + 左下角简介与底部极细进度条
                _buildImmersiveOverlayUi(item),
              ],
            );
          },
        ),

        // 顶部极简透明返回与队列角标
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    '${_effectiveSource.name} · ${_currentIndex + 1}/${_items.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '小窗连选',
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
    final eps = _episodesFor(item);
    final epIdx = _activeEpIdxFor(item, eps);
    final isCoverMode = _playerController.aspectMode == PlayerAspectMode.cover;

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
                // 左下角作者 / 标题 / 选集状态 / 标签
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if ((item.creatorName?.isNotEmpty ?? false) ||
                          (item.creatorId?.isNotEmpty ?? false))
                        GestureDetector(
                          onTap: () {
                            if (_isLocal ||
                                item.creatorId == null ||
                                item.creatorId!.isEmpty) {
                              return;
                            }
                            context.push(
                              AppRoutePaths.creator,
                              extra: CreatorRouteArgs(
                                source: _effectiveSource,
                                creatorId: item.creatorId!,
                                creatorName: item.creatorName,
                                creatorAvatar: item.creatorAvatar,
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!_isLocal &&
                                  item.creatorAvatar != null &&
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
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                      if (eps.length > 1) ...[
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => _openEpisodesDrawer(item, eps),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '正在播放 ${eps[epIdx].title} / 共 ${eps.length} 集  ›',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ] else if (item.subtitle != null &&
                          item.subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.subtitle!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (!_isLocal && item.tags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: item.tags.take(4).map((tag) {
                            final rawLabel = (tag.title ?? tag.id).trim();
                            // 避免源数据自带 # 前缀时重复拼接双 ##
                            final displayLabel = rawLabel.startsWith('#')
                                ? rawLabel
                                : '#$rawLabel';
                            return InkWell(
                              onTap: () {
                                context.push(
                                  AppRoutePaths.tag,
                                  extra: TagListRouteArgs(
                                    source: _effectiveSource,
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
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  displayLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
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

                // 右侧极简悬浮交互柱
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StreamBuilder<bool>(
                      stream: _db.watchIsFavorite(
                        _effectiveSource.id,
                        item.id,
                      ),
                      initialData: false,
                      builder: (ctx, snap) {
                        final fav = snap.data ?? false;
                        return _ShortActionButton(
                          icon: fav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          iconColor:
                              fav ? AppTheme.accentCoral : Colors.white,
                          label: fav ? '已收藏' : '收藏',
                          onTap: () => _toggleFavorite(item),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    if (eps.length > 1) ...[
                      _ShortActionButton(
                        icon: Icons.format_list_numbered_rounded,
                        label: '选集 ${epIdx + 1}/${eps.length}',
                        onTap: () => _openEpisodesDrawer(item, eps),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (!_isLocal && item.canDownload) ...[
                      StreamBuilder<List<DownloadTaskRecord>>(
                        stream: downloader.tasksStream,
                        initialData: downloader.currentTasks,
                        builder: (ctx, snap) {
                          final tasks = snap.data ?? const [];
                          DownloadTaskRecord? matched;
                          for (final t in tasks) {
                            if (t.sourceId == _effectiveSource.id &&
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
                                    content: Text('已离线缓存完毕，播放优先走本地'),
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
                    _ShortActionButton(
                      icon: Icons.speed_rounded,
                      label: '${_playerController.rate}x',
                      onTap: _cyclePlaybackSpeed,
                    ),
                    const SizedBox(height: 14),
                    _ShortActionButton(
                      icon: isCoverMode
                          ? Icons.fit_screen_rounded
                          : Icons.aspect_ratio_rounded,
                      label: isCoverMode ? '铺满' : '适应',
                      onTap: _toggleCoverFit,
                    ),
                    const SizedBox(height: 10),
                    IconButton(
                      tooltip: '更多与投屏',
                      color: Colors.white,
                      onPressed: () => _openMoreActionSheet(item),
                      icon: const Icon(Icons.more_horiz_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 底部 2.2px 极简可拖动进度条
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isDraggingProgress)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_formatDuration(Duration(milliseconds: _draggingProgressMs.round()))} / ${_formatDuration(_playerController.duration)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                SizedBox(
                  height: 20,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: _isDraggingProgress ? 4.2 : 2.2,
                      thumbShape: RoundSliderThumbShape(
                        enabledThumbRadius: _isDraggingProgress ? 6 : 3,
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

  void _openMoreActionSheet(MediaItem item) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('播放参数与高级设置'),
              onTap: () {
                Navigator.pop(ctx);
                _openShortSettings();
              },
            ),
            ListTile(
              leading: const Icon(Icons.cast_rounded),
              title: const Text('DLNA 局域网投屏'),
              onTap: () {
                Navigator.pop(ctx);
                final st = _playerController.activeStream;
                if (st == null || st.url.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('当前暂无可供投屏的媒体流')),
                  );
                  return;
                }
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
            if (!_isLocal && item.detailTarget != null)
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('切换传统选集详情视图'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(
                    AppRoutePaths.detail,
                    extra: DetailRouteArgs(
                      source: _effectiveSource,
                      target: item.detailTarget!,
                      item: item,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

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
                        '点击卡片无缝切播（共 ${_items.length} 条）',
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
                                .withValues(alpha: 0.35),
                        width: isPlayingThis ? 2 : 0.75,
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
                              if (_isLocal)
                                Container(
                                  color: const Color(0xFF14151A),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white54,
                                    size: 28,
                                  ),
                                )
                              else
                                PlayerCoverImage(resource: item.cover),
                              if (isPlayingThis)
                                Container(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    '播放中',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.34),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 23),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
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
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: task!.progress > 0 ? task!.progress : null,
                  strokeWidth: 2.8,
                  backgroundColor: Colors.white24,
                  color: Colors.white,
                ),
                Text(
                  '$pct%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            task!.status == DownloadStatus.paused ? '已暂停' : '缓存中',
            style: const TextStyle(color: Colors.white, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
