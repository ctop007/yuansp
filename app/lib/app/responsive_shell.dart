import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/navigation/app_routes.dart';
import '../core/providers/app_providers.dart';
import '../shared/widgets/responsive_breakpoints.dart';
import 'theme/app_theme.dart';

/// 顶层 3 Tab 导航项定义（本地播放器为主，解析源与我的简洁收纳）。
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
    label: '本地',
    icon: Icons.play_circle_outline_rounded,
    selectedIcon: Icons.play_circle_filled_rounded,
  ),
  _NavDestination(
    path: AppRoutePaths.sources,
    label: '源',
    icon: Icons.extension_outlined,
    selectedIcon: Icons.extension_rounded,
  ),
  _NavDestination(
    path: AppRoutePaths.mine,
    label: '我的',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// 全平台自适应极简导航外框（手机端精简底部栏 / 平板与桌面端极窄侧栏 + 快捷键支持）。
class ResponsiveShell extends ConsumerWidget {
  const ResponsiveShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  /// 当前激活的顶层路由路径。
  final String currentPath;

  /// 当前子路由内容组件。
  final Widget child;

  int get _selectedIndex {
    final idx = _topDestinations.indexWhere((d) => d.path == currentPath);
    return idx < 0 ? 0 : idx;
  }

  void _onSelectTab(BuildContext context, int index) {
    final target = _topDestinations[index].path;
    if (target != currentPath) {
      context.go(target);
    }
  }

  void _openSearch(BuildContext context, WidgetRef ref) {
    final visible = ref.read(installedSourcesProvider).value ?? const [];
    if (visible.isEmpty) return;
    final activeSourceId = ref.read(activeSourceProvider)?.manifest.id;
    context.push(
      AppRoutePaths.search,
      extra: SearchRouteArgs(initialSourceId: activeSourceId),
    );
  }

  void _cycleThemeMode(WidgetRef ref) {
    ref.read(appSettingsProvider.notifier).updateSettings(
          (current) => current.copyWith(
            themeMode: AppTheme.nextThemeMode(current.themeMode),
          ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = context.formFactor != DeviceFormFactor.mobile;

    final shell = isWide
        ? _buildWideShell(context, ref)
        : _buildMobileShell(context);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _openSearch(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _openSearch(context, ref),
      },
      child: Focus(autofocus: false, child: shell),
    );
  }

  Widget _buildMobileShell(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.navigationBarTheme.backgroundColor,
          border: Border(
            top: BorderSide(color: colors.cardBorder, width: 0.75),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => _onSelectTab(context, idx),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: _topDestinations
              .map(
                (dest) => NavigationDestination(
                  icon: Icon(dest.icon),
                  selectedIcon: Icon(dest.selectedIcon),
                  label: dest.label,
                ),
              )
              .toList(growable: false),
        ),
      ),
    );
  }

  Widget _buildWideShell(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final themeMode =
        ref.watch(appSettingsProvider).value?.themeMode ?? ThemeMode.system;

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 76,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              border: Border(
                right: BorderSide(color: colors.cardBorder, width: 0.75),
              ),
            ),
            child: Column(
              children: [
                SizedBox(height: !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS ? 28 : 16),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: theme.colorScheme.onPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (idx) => _onSelectTab(context, idx),
                    labelType: NavigationRailLabelType.all,
                    destinations: _topDestinations
                        .map(
                          (dest) => NavigationRailDestination(
                            icon: Icon(dest.icon),
                            selectedIcon: Icon(dest.selectedIcon),
                            label: Text(dest.label),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: IconButton(
                    tooltip: '切换亮暗主题（${AppTheme.themeModeLabel(themeMode)}）',
                    onPressed: () => _cycleThemeMode(ref),
                    icon: Icon(
                      switch (themeMode) {
                        ThemeMode.light => Icons.light_mode_rounded,
                        ThemeMode.dark => Icons.dark_mode_rounded,
                        ThemeMode.system => Icons.brightness_auto_rounded,
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
