import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../shared/widgets/filter_group_bar.dart';
import '../../../shared/widgets/media_cover_image.dart';
import '../../../shared/widgets/pill_tab_bar.dart';
import '../../../shared/widgets/responsive_breakpoints.dart';
import '../../../shared/widgets/section_renderer.dart';
import '../../../shared/widgets/state_views.dart';

/// 猿视频首页内容流页面（支持源快捷切换、源总览网格模式、分类胶囊栏、多维筛选与无限分页）。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchOnlyController = TextEditingController();

  bool _showSourceOverview = false;
  String? _loadedSourceId;
  int _loadTicket = 0;

  bool _loadingTabs = false;
  Object? _tabsError;
  List<CategoryTab> _tabs = const [];
  int _selectedTabIndex = 0;

  bool _loadingPage = false;
  bool _loadingMore = false;
  Object? _pageError;
  List<ContentSection> _sections = const [];
  List<FilterGroup> _dynamicFilters = const [];
  Map<String, String> _selectedFilters = const {};
  bool _hasMore = false;
  int _nextPage = 2;
  bool _searchOnlyHint = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchOnlyController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_loadingPage || _loadingMore || !_hasMore || _showSourceOverview) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      final active = ref.read(activeSourceProvider);
      if (active != null && _tabs.isNotEmpty) {
        _loadTabPage(active.manifest, _tabs[_selectedTabIndex], loadMore: true);
      }
    }
  }

  Future<void> _loadSourceHome(SourceManifest source, {bool force = false}) async {
    if (!force && _loadedSourceId == source.id) return;
    _loadedSourceId = source.id;
    final ticket = ++_loadTicket;

    setState(() {
      _loadingTabs = true;
      _tabsError = null;
      _tabs = const [];
      _selectedTabIndex = 0;
      _sections = const [];
      _dynamicFilters = const [];
      _selectedFilters = const {};
      _pageError = null;
      _hasMore = false;
      _nextPage = 2;
      _searchOnlyHint = false;
    });

    try {
      final service = ref.read(sourceExecutionServiceProvider);
      final rawTabs = await service.loadHomeTabs(source);
      if (!mounted || ticket != _loadTicket) return;

      final effectiveTabs = rawTabs.isNotEmpty
          ? rawTabs
          : <CategoryTab>[
              const CategoryTab(
                id: 'home',
                title: '推荐',
                target: PageTarget(type: 'home', id: 'home', title: '推荐'),
              ),
            ];

      setState(() {
        _loadingTabs = false;
        _tabs = effectiveTabs;
        _selectedTabIndex = 0;
        _selectedFilters = _buildDefaultFilters(effectiveTabs.first.filters);
      });

      await _loadTabPage(source, effectiveTabs.first, ticket: ticket);
    } catch (e) {
      if (!mounted || ticket != _loadTicket) return;
      setState(() {
        _loadingTabs = false;
        _tabsError = e;
      });
    }
  }

  Map<String, String> _buildDefaultFilters(List<FilterGroup> groups) {
    final defaults = <String, String>{};
    for (final group in groups) {
      if (group.defaultValue != null && group.defaultValue!.isNotEmpty) {
        defaults[group.key] = group.defaultValue!;
      } else if (group.options.isNotEmpty) {
        defaults[group.key] = group.options.first.value;
      }
    }
    return defaults;
  }

  Future<void> _loadTabPage(
    SourceManifest source,
    CategoryTab tab, {
    bool loadMore = false,
    int? ticket,
  }) async {
    final activeTicket = ticket ?? ++_loadTicket;
    final targetPage = loadMore ? _nextPage : 1;

    setState(() {
      if (loadMore) {
        _loadingMore = true;
      } else {
        _loadingPage = true;
        _pageError = null;
        _searchOnlyHint = false;
      }
    });

    try {
      final service = ref.read(sourceExecutionServiceProvider);
      final pageData = await service.loadSectionPage(
        source,
        tab.target,
        page: targetPage,
        filters: _selectedFilters,
      );
      if (!mounted || activeTicket != _loadTicket) return;

      setState(() {
        if (loadMore) {
          _loadingMore = false;
          _sections = _mergeSections(_sections, pageData.sections);
        } else {
          _loadingPage = false;
          _sections = pageData.sections;
          _dynamicFilters = pageData.filters;
          _searchOnlyHint = pageData.searchOnlyHint;
        }
        _hasMore = pageData.hasMore;
        _nextPage = pageData.nextPage ?? (targetPage + 1);
      });
    } catch (e) {
      if (!mounted || activeTicket != _loadTicket) return;
      setState(() {
        if (loadMore) {
          _loadingMore = false;
        } else {
          _loadingPage = false;
          _pageError = e;
        }
      });
      if (loadMore && mounted) {
        final msg = e is YspException ? e.userMessage : '加载更多失败，请稍后重试';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    }
  }

  List<ContentSection> _mergeSections(
    List<ContentSection> existing,
    List<ContentSection> incoming,
  ) {
    if (incoming.isEmpty) return existing;
    if (existing.isEmpty) return incoming;

    final result = List<ContentSection>.from(existing);
    for (var i = 0; i < incoming.length; i++) {
      final nextSec = incoming[i];
      if (i == 0 && result.isNotEmpty) {
        final last = result.last;
        final isGridMergeable =
            last.layoutHint != LayoutHint.bannerCarousel &&
            last.layoutHint != LayoutHint.horizontalRail &&
            (last.id == nextSec.id ||
                ((nextSec.title == null || nextSec.title!.isEmpty) &&
                    last.layoutHint == nextSec.layoutHint));
        if (isGridMergeable) {
          result[result.length - 1] = ContentSection(
            id: last.id,
            title: last.title,
            layoutHint: last.layoutHint,
            moreTarget: last.moreTarget ?? nextSec.moreTarget,
            items: [...last.items, ...nextSec.items],
            cacheTtlSec: last.cacheTtlSec,
          );
          continue;
        }
      }
      result.add(nextSec);
    }
    return result;
  }

  void _selectCategoryTab(SourceManifest source, int index) {
    if (index == _selectedTabIndex && !_loadingPage) return;
    final tab = _tabs[index];
    setState(() {
      _selectedTabIndex = index;
      _sections = const [];
      _dynamicFilters = const [];
      _selectedFilters = _buildDefaultFilters(tab.filters);
      _hasMore = false;
      _nextPage = 2;
    });
    _loadTabPage(source, tab);
  }

  void _onFilterChanged(SourceManifest source, String groupKey, String value) {
    if (_selectedFilters[groupKey] == value) return;
    setState(() {
      _selectedFilters = {
        ..._selectedFilters,
        groupKey: value,
      };
      _nextPage = 2;
    });
    if (_tabs.isNotEmpty) {
      _loadTabPage(source, _tabs[_selectedTabIndex]);
    }
  }

  void _toggleHiddenSourcesEgg() {
    ref.read(appSettingsProvider.notifier).toggleHiddenSourcesVisible();
    final nextVisible =
        ref.read(appSettingsProvider).value?.showHiddenSources ?? false;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextVisible
              ? '已临时显示隐藏源模块（重启应用后自动恢复隐藏）'
              : '已重新隐藏私密源模块',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openSourceSwitcherSheet(
    List<InstalledSourceEntry> sources,
    InstalledSourceEntry? active,
  ) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final colors = context.appColors;
        return SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
                  child: Row(
                    children: [
                      const Text(
                        '切换视频源',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          context.go(AppRoutePaths.sources);
                        },
                        icon: const Icon(Icons.extension_outlined, size: 17),
                        label: const Text('管理源'),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: colors.cardBorder),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    itemCount: sources.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final entry = sources[index];
                      final m = entry.manifest;
                      final selected = m.id == active?.manifest.id;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: selected
                                ? theme.colorScheme.primary
                                : colors.cardBorder,
                          ),
                        ),
                        tileColor: selected
                            ? theme.colorScheme.primary.withValues(alpha: 0.08)
                            : null,
                        leading: _SourceAvatar(manifest: m, size: 38),
                        title: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${sourceEngineLabel(m.engineType)} · v${m.version}'
                          '${m.author.isNotEmpty ? ' · ${m.author}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.subtleText,
                          ),
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: theme.colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.pop(context, m.id),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      ref.read(activeSourceIdProvider.notifier).select(chosen);
      setState(() => _showSourceOverview = false);
      final found = sources.where((e) => e.manifest.id == chosen).firstOrNull;
      if (found != null) {
        _loadSourceHome(found.manifest, force: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sourcesAsync = ref.watch(installedSourcesProvider);
    final activeSource = ref.watch(activeSourceProvider);
    final showHidden =
        ref.watch(appSettingsProvider).value?.showHiddenSources ?? false;

    ref.listen<InstalledSourceEntry?>(activeSourceProvider, (prev, next) {
      if (next != null && next.manifest.id != _loadedSourceId) {
        _loadSourceHome(next.manifest, force: true);
      }
    });

    if (activeSource != null &&
        _loadedSourceId == null &&
        !_loadingTabs &&
        _tabsError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && activeSource.manifest.id != _loadedSourceId) {
          _loadSourceHome(activeSource.manifest);
        }
      });
    }

    final visibleSources = sourcesAsync.value ?? const <InstalledSourceEntry>[];

    return Scaffold(
      appBar: _buildAppBar(
        context,
        visibleSources: visibleSources,
        activeSource: activeSource,
        showHidden: showHidden,
      ),
      body: sourcesAsync.when(
        loading: () => const AppLoadingView(message: '正在初始化视频源...'),
        error: (err, _) => AppErrorView(
          error: err,
          title: '读取本地视频源失败',
          onRetry: () => ref.invalidate(allInstalledSourcesProvider),
        ),
        data: (sources) {
          if (sources.isEmpty) {
            return AppEmptyView(
              icon: Icons.extension_outlined,
              title: '还没有启用的视频源',
              subtitle: '猿视频采用纯开源 YSP-v2 模块化架构。前往「源管理与源商店」导入内置示例源、GitHub 订阅仓库或本地 JS/M3U 源即可开始观影。',
              actionLabel: '前往源管理与源商店',
              onAction: () => context.go(AppRoutePaths.sources),
              secondaryLabel: '直链 / 本地播放',
              onSecondaryAction: () => context.go(AppRoutePaths.toolbox),
            );
          }

          if (_showSourceOverview) {
            return _SourceOverviewGrid(
              sources: sources,
              activeSourceId: activeSource?.manifest.id,
              onSelectSource: (entry) {
                ref.read(activeSourceIdProvider.notifier).select(entry.manifest.id);
                setState(() => _showSourceOverview = false);
                _loadSourceHome(entry.manifest, force: true);
              },
              onManageSources: () => context.go(AppRoutePaths.sources),
            );
          }

          final current = activeSource ?? sources.first;
          return _buildSourceContentBody(context, current.manifest);
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required List<InstalledSourceEntry> visibleSources,
    required InstalledSourceEntry? activeSource,
    required bool showHidden,
  }) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final compactWidth = MediaQuery.sizeOf(context).width < 430;

    return AppBar(
      titleSpacing: ResponsiveBreakpoints.pagePaddingForWidth(
        MediaQuery.sizeOf(context).width,
      ),
      title: Row(
        children: [
          GestureDetector(
            onLongPress: _toggleHiddenSourcesEgg,
            behavior: HitTestBehavior.opaque,
            child: Tooltip(
              message: '猿视频（长按切换隐藏源可见性）',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary,
                          AppTheme.accentCobalt,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  if (!compactWidth) ...[
                    const SizedBox(width: 9),
                    const Text(
                      '猿视频',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (showHidden) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '私密',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: colors.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (visibleSources.isNotEmpty && activeSource != null) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: _SourceSwitcherPill(
                    manifest: activeSource.manifest,
                    onTap: () => _openSourceSwitcherSheet(
                      visibleSources,
                      activeSource,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (visibleSources.isNotEmpty)
          IconButton(
            tooltip: _showSourceOverview ? '返回内容流' : '源总览卡片网格',
            onPressed: () {
              setState(() => _showSourceOverview = !_showSourceOverview);
            },
            icon: Icon(
              _showSourceOverview
                  ? Icons.view_stream_rounded
                  : Icons.grid_view_rounded,
              color: _showSourceOverview ? theme.colorScheme.primary : null,
            ),
          ),
        IconButton(
          tooltip: '搜索影片',
          onPressed: () => context.push(
            AppRoutePaths.search,
            extra: SearchRouteArgs(initialSourceId: activeSource?.manifest.id),
          ),
          icon: const Icon(Icons.search_rounded),
        ),
        IconButton(
          tooltip: '应用设置',
          onPressed: () => context.push(AppRoutePaths.settings),
          icon: const Icon(Icons.settings_outlined),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildSourceContentBody(
    BuildContext context,
    SourceManifest source,
  ) {
    if (_loadingTabs) {
      return const AppLoadingView(message: '正在加载首页分类...');
    }

    if (_tabsError != null) {
      return AppErrorView(
        error: _tabsError!,
        title: '无法加载「${source.name}」首页分类',
        onRetry: () => _loadSourceHome(source, force: true),
        secondaryLabel: '查看运行日志',
        onSecondaryAction: () => context.push(AppRoutePaths.sourceLogs),
      );
    }

    final activeTab = _tabs.isNotEmpty ? _tabs[_selectedTabIndex] : null;
    final mergedFilterGroups = _mergeFilterGroups(
      activeTab?.filters ?? const [],
      _dynamicFilters,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final padding = ResponsiveBreakpoints.pagePaddingForWidth(width);

        return RefreshIndicator(
          onRefresh: () async {
            if (activeTab != null) {
              await _loadTabPage(source, activeTab);
            } else {
              await _loadSourceHome(source, force: true);
            }
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (_tabs.length > 1)
                SliverToBoxAdapter(
                  child: PillCategoryTabBar(
                    tabs: _tabs,
                    selectedIndex: _selectedTabIndex,
                    horizontalPadding: padding,
                    onSelected: (idx) => _selectCategoryTab(source, idx),
                  ),
                ),
              if (mergedFilterGroups.isNotEmpty)
                SliverToBoxAdapter(
                  child: FilterGroupBar(
                    groups: mergedFilterGroups,
                    selectedFilters: _selectedFilters,
                    horizontalPadding: padding,
                    onChanged: (k, v) => _onFilterChanged(source, k, v),
                  ),
                ),
              if (_loadingPage)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppLoadingView(message: '正在获取片单内容...'),
                )
              else if (_pageError != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppErrorView(
                    error: _pageError!,
                    title: '加载内容失败',
                    onRetry: activeTab != null
                        ? () => _loadTabPage(source, activeTab)
                        : () => _loadSourceHome(source, force: true),
                    secondaryLabel: '查看运行日志',
                    onSecondaryAction: () =>
                        context.push(AppRoutePaths.sourceLogs),
                  ),
                )
              else if (_searchOnlyHint)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _SearchOnlySourceGuide(
                    source: source,
                    controller: _searchOnlyController,
                    onSubmit: (kw) {
                      context.push(
                        AppRoutePaths.search,
                        extra: SearchRouteArgs(
                          initialKeyword: kw,
                          initialSourceId: source.id,
                        ),
                      );
                    },
                  ),
                )
              else if (_sections.every((s) => s.items.isEmpty))
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppEmptyView(
                    icon: Icons.movie_filter_outlined,
                    title: '当前分类暂无内容',
                    subtitle: '可以尝试切换筛选条件、刷新页面，或切换到其他视频源探索。',
                    actionLabel: '刷新重试',
                    onAction: activeTab != null
                        ? () => _loadTabPage(source, activeTab)
                        : null,
                    secondaryLabel: '切换视频源',
                    onSecondaryAction: () =>
                        setState(() => _showSourceOverview = true),
                  ),
                )
              else ...[
                for (final section in _sections)
                  ...buildSectionSlivers(
                    context: context,
                    source: source,
                    section: section,
                    availableWidth: width,
                  ),
                SliverToBoxAdapter(
                  child: _PaginationFooter(
                    loadingMore: _loadingMore,
                    hasMore: _hasMore,
                    onLoadMore: activeTab != null
                        ? () => _loadTabPage(source, activeTab, loadMore: true)
                        : null,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  List<FilterGroup> _mergeFilterGroups(
    List<FilterGroup> tabFilters,
    List<FilterGroup> pageFilters,
  ) {
    if (tabFilters.isEmpty) return pageFilters;
    if (pageFilters.isEmpty) return tabFilters;
    final seen = <String>{for (final g in tabFilters) g.key};
    return [
      ...tabFilters,
      for (final g in pageFilters)
        if (seen.add(g.key)) g,
    ];
  }
}

/// 顶部源快捷切换胶囊按钮。
class _SourceSwitcherPill extends StatelessWidget {
  const _SourceSwitcherPill({
    required this.manifest,
    required this.onTap,
  });

  final SourceManifest manifest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Material(
      color: colors.mutedSurface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SourceAvatar(manifest: manifest, size: 20),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  manifest.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: colors.subtleText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 源图标或首字徽章头像。
class _SourceAvatar extends StatelessWidget {
  const _SourceAvatar({
    required this.manifest,
    required this.size,
  });

  final SourceManifest manifest;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconUrl = manifest.icon?.trim() ?? '';
    if (iconUrl.isNotEmpty) {
      return MediaCoverImage(
        url: iconUrl,
        headers: manifest.headers,
        width: size,
        height: size,
        borderRadius: BorderRadius.circular(size * 0.28),
        placeholderIcon: Icons.extension_rounded,
      );
    }

    final initial = manifest.name.trim().isNotEmpty
        ? manifest.name.trim().substring(0, 1)
        : '源';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.48,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

/// 源总览卡片网格视图（延续旧版模块入口直觉，一屏直达所有可用视频源）。
class _SourceOverviewGrid extends StatelessWidget {
  const _SourceOverviewGrid({
    required this.sources,
    required this.activeSourceId,
    required this.onSelectSource,
    required this.onManageSources,
  });

  final List<InstalledSourceEntry> sources;
  final String? activeSourceId;
  final ValueChanged<InstalledSourceEntry> onSelectSource;
  final VoidCallback onManageSources;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final padding = ResponsiveBreakpoints.pagePaddingForWidth(width);
        final columns = width < 600 ? 1 : (width < 1050 ? 2 : 3);
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(padding, 16, padding, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '源总览入口',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '点击任意已启用视频源卡片即可切换并浏览其内容流（共 ${sources.length} 个可用）',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: onManageSources,
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('源管理'),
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
                  mainAxisSpacing: 14,
                  mainAxisExtent: 146.0 * textScale.clamp(1.0, 1.35),
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final entry = sources[index];
                    final m = entry.manifest;
                    final isActive = m.id == activeSourceId;
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: isActive
                              ? theme.colorScheme.primary
                              : colors.cardBorder,
                          width: isActive ? 1.6 : 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: () => onSelectSource(entry),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _SourceAvatar(manifest: m, size: 42),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                m.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (isActive)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: theme
                                                      .colorScheme
                                                      .primary
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  '当前',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: theme
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${sourceEngineLabel(m.engineType)} · v${m.version}'
                                          '${m.author.isNotEmpty ? ' · ${m.author}' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colors.subtleText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: Text(
                                  m.description.isNotEmpty
                                      ? m.description
                                      : '支持标准 YSP-v2 协议接入的模块化视频源。',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: colors.subtleText,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final cap in m.capabilities.take(4))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.mutedSurface,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        sourceCapabilityLabel(cap),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: colors.subtleText,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: sources.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 仅支持搜索的视频源引导页。
class _SearchOnlySourceGuide extends StatelessWidget {
  const _SearchOnlySourceGuide({
    required this.source,
    required this.controller,
    required this.onSubmit,
  });

  final SourceManifest source;
  final TextEditingController controller;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.manage_search_rounded,
                      size: 30,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '该源仅支持关键词搜索',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '「${source.name}」未提供首页推荐流，请在下方直接输入片名或关键词进行检索。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: colors.subtleText,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: '输入片名、演员或关键词...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onSubmitted: (val) => onSubmit(val.trim()),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => onSubmit(controller.text.trim()),
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: const Text('前往搜索'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 分页底部加载状态指示条。
class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({
    required this.loadingMore,
    required this.hasMore,
    this.onLoadMore,
  });

  final bool loadingMore;
  final bool hasMore;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Center(
        child: loadingMore
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  SizedBox(width: 10),
                  Text('正在加载下一页...', style: TextStyle(fontSize: 13)),
                ],
              )
            : hasMore
            ? TextButton.icon(
                onPressed: onLoadMore,
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('点击加载更多'),
              )
            : Text(
                '已经到底啦',
                style: TextStyle(fontSize: 12.5, color: colors.subtleText),
              ),
      ),
    );
  }
}
