import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/navigation/app_routes.dart';
import '../core/providers/app_providers.dart';
import '../shared/widgets/responsive_breakpoints.dart';
import 'theme/app_theme.dart';

/// 顶层导航目的地定义。
class _NavDestination {
  const _NavDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavDestination> _topDestinations = [
  _NavDestination(
    path: AppRoutePaths.home,
    label: '首页',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  _NavDestination(
    path: AppRoutePaths.sources,
    label: '源管理',
    icon: Icons.extension_outlined,
    selectedIcon: Icons.extension_rounded,
  ),
  _NavDestination(
    path: AppRoutePaths.toolbox,
    label: '工具箱',
    icon: Icons.handyman_outlined,
    selectedIcon: Icons.handyman_rounded,
  ),
  _NavDestination(
    path: AppRoutePaths.library,
    label: '书架',
    icon: Icons.bookmarks_outlined,
    selectedIcon: Icons.bookmarks_rounded,
  ),
];

/// 全平台自适应导航外框（手机底部导航 / 平板侧边 Rail / 桌面可展开侧栏 + Cmd/Ctrl+K 搜索快捷键）。
class ResponsiveShell extends ConsumerStatefulWidget {
  const ResponsiveShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  /// 当前匹配到的顶层路径。
  final String currentPath;

  /// 当前激活的页面子树。
  final Widget child;

  @override
  ConsumerState<ResponsiveShell> createState() => _ResponsiveShellState();
}

class _ResponsiveShellState extends ConsumerState<ResponsiveShell> {
  bool _desktopExpanded = true;

  int get _selectedIndex {
    final idx = _topDestinations.indexWhere((d) => d.path == widget.currentPath);
    return idx < 0 ? 0 : idx;
  }

  void _onSelectTab(int index) {
    final target = _topDestinations[index].path;
    if (target != widget.currentPath) {
      context.go(target);
    }
  }

  void _openSearch() {
    final currentUri = GoRouterState.of(context).uri.path;
    if (currentUri == AppRoutePaths.search) return;
    final activeSourceId = ref.read(activeSourceProvider)?.manifest.id;
    context.push(
      AppRoutePaths.search,
      extra: SearchRouteArgs(initialSourceId: activeSourceId),
    );
  }

  void _openSettings() {
    context.push(AppRoutePaths.settings);
  }

  void _cycleThemeMode() {
    ref.read(appSettingsProvider.notifier).updateSettings(
          (current) => current.copyWith(
            themeMode: AppTheme.nextThemeMode(current.themeMode),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final formFactor = context.formFactor;
    final shortcutLabel = _isApplePlatform ? '⌘ K' : 'Ctrl K';

    final body = switch (formFactor) {
      DeviceFormFactor.mobile => _buildMobileShell(context),
      DeviceFormFactor.tablet => _buildTabletShell(context, shortcutLabel),
      DeviceFormFactor.desktop => _buildDesktopShell(context, shortcutLabel),
    };

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _openSearch,
      },
      child: Focus(
        autofocus: false,
        child: body,
      ),
    );
  }

  /// 手机端：底部悬浮微边框导航栏。
  Widget _buildMobileShell(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.navigationBarTheme.backgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(
            top: BorderSide(color: colors.cardBorder, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.shadow,
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onSelectTab,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              for (final item in _topDestinations)
                NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: item.label,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 平板端：左侧 NavigationRail + 顶部快捷搜索/设置入口。
  Widget _buildTabletShell(BuildContext context, String shortcutLabel) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final themeMode =
        ref.watch(appSettingsProvider).value?.themeMode ?? ThemeMode.system;

    return Scaffold(
      body: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: theme.navigationRailTheme.backgroundColor,
              border: Border(
                right: BorderSide(color: colors.cardBorder, width: 1),
              ),
            ),
            child: SafeArea(
              right: false,
              child: NavigationRail(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _onSelectTab,
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.75,
                leading: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 12),
                  child: Column(
                    children: [
                      const _BrandLogoBadge(compact: true),
                      const SizedBox(height: 12),
                      Tooltip(
                        message: '聚合搜索 ($shortcutLabel)',
                        child: IconButton.filledTonal(
                          onPressed: _openSearch,
                          icon: const Icon(Icons.search_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Tooltip(
                        message: '应用设置',
                        child: IconButton(
                          onPressed: _openSettings,
                          icon: const Icon(Icons.settings_outlined, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Tooltip(
                        message: '切换主题：${AppTheme.themeModeLabel(themeMode)}',
                        child: IconButton(
                          onPressed: _cycleThemeMode,
                          icon: Icon(_themeModeIcon(themeMode), size: 20),
                        ),
                      ),
                    ),
                  ),
                ),
                destinations: [
                  for (final item in _topDestinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: Text(item.label),
                    ),
                ],
              ),
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }

  /// 桌面端：左侧可展开侧边导航栏（含品牌标识、开源版本徽标、快捷键搜索提示与设置入口）。
  Widget _buildDesktopShell(BuildContext context, String shortcutLabel) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final themeMode =
        ref.watch(appSettingsProvider).value?.themeMode ?? ThemeMode.system;
    final sidebarWidth = _desktopExpanded ? 236.0 : 78.0;

    return Scaffold(
      body: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: sidebarWidth,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              border: Border(
                right: BorderSide(color: colors.cardBorder, width: 1),
              ),
            ),
            child: SafeArea(
              right: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _desktopExpanded ? 16 : 12,
                      16,
                      _desktopExpanded ? 12 : 12,
                      12,
                    ),
                    child: _desktopExpanded
                        ? Row(
                            children: [
                              const _BrandLogoBadge(compact: false),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '猿视频',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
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
                                        '开源版 v2.0',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: '收起侧栏',
                                onPressed: () =>
                                    setState(() => _desktopExpanded = false),
                                icon: Icon(
                                  Icons.menu_open_rounded,
                                  size: 20,
                                  color: colors.subtleText,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              const _BrandLogoBadge(compact: true),
                              const SizedBox(height: 8),
                              IconButton(
                                tooltip: '展开侧栏',
                                onPressed: () =>
                                    setState(() => _desktopExpanded = true),
                                icon: Icon(
                                  Icons.menu_rounded,
                                  size: 20,
                                  color: colors.subtleText,
                                ),
                              ),
                            ],
                          ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: _desktopExpanded ? 14 : 12,
                      vertical: 4,
                    ),
                    child: _QuickSearchButton(
                      expanded: _desktopExpanded,
                      shortcutLabel: shortcutLabel,
                      onTap: _openSearch,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: _desktopExpanded ? 12 : 10,
                      ),
                      children: [
                        for (var i = 0; i < _topDestinations.length; i++)
                          _DesktopNavItem(
                            item: _topDestinations[i],
                            selected: i == _selectedIndex,
                            expanded: _desktopExpanded,
                            onTap: () => _onSelectTab(i),
                          ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: colors.cardBorder),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: _desktopExpanded ? 12 : 10,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        _DesktopUtilityTile(
                          icon: _themeModeIcon(themeMode),
                          label: AppTheme.themeModeLabel(themeMode),
                          expanded: _desktopExpanded,
                          tooltip: '切换外观主题',
                          onTap: _cycleThemeMode,
                        ),
                        const SizedBox(height: 4),
                        _DesktopUtilityTile(
                          icon: Icons.settings_outlined,
                          label: '应用设置',
                          expanded: _desktopExpanded,
                          tooltip: '应用设置',
                          onTap: _openSettings,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }

  static bool get _isApplePlatform {
    return defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static IconData _themeModeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => Icons.brightness_auto_outlined,
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
    };
  }
}

class _BrandLogoBadge extends StatelessWidget {
  const _BrandLogoBadge({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final size = compact ? 38.0 : 36.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primary,
            AppTheme.accentCobalt,
          ],
        ),
        borderRadius: BorderRadius.circular(11),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Icon(
        Icons.play_circle_filled_rounded,
        color: Colors.white,
        size: 21,
      ),
    );
  }
}

class _QuickSearchButton extends StatelessWidget {
  const _QuickSearchButton({
    required this.expanded,
    required this.shortcutLabel,
    required this.onTap,
  });

  final bool expanded;
  final String shortcutLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final theme = Theme.of(context);

    if (!expanded) {
      return Tooltip(
        message: '全局聚合搜索 ($shortcutLabel)',
        child: Material(
          color: colors.mutedSurface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.cardBorder),
              ),
              child: Icon(
                Icons.search_rounded,
                size: 20,
                color: colors.subtleText,
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: colors.mutedSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 18, color: colors.subtleText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '搜索影片或源',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.subtleText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.cardBorder),
                ),
                child: Text(
                  shortcutLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: colors.subtleText,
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

class _DesktopNavItem extends StatelessWidget {
  const _DesktopNavItem({
    required this.item,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final _NavDestination item;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    final tile = Material(
      color: selected
          ? theme.colorScheme.primary.withValues(alpha: 0.13)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
          child: Row(
            mainAxisAlignment:
                expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(
                selected ? item.selectedIcon : item.icon,
                size: 21,
                color: selected ? theme.colorScheme.primary : colors.subtleText,
              ),
              if (expanded) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: expanded ? tile : Tooltip(message: item.label, child: tile),
    );
  }
}

class _DesktopUtilityTile extends StatelessWidget {
  const _DesktopUtilityTile({
    required this.icon,
    required this.label,
    required this.expanded,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool expanded;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final tile = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
          child: Row(
            mainAxisAlignment:
                expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: colors.subtleText),
              if (expanded) ...[
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return expanded ? tile : Tooltip(message: tooltip, child: tile);
  }
}
