import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_protocol/ysp_protocol.dart';
import 'package:yuansp_app/core/navigation/app_routes.dart';
import 'package:yuansp_app/features/home/presentation/creator_profile_page.dart';
import 'package:yuansp_app/features/home/presentation/home_page.dart';
import 'package:yuansp_app/features/home/presentation/tag_list_page.dart';
import 'package:yuansp_app/features/library/presentation/library_page.dart';
import 'package:yuansp_app/features/player/presentation/direct_play_page.dart';
import 'package:yuansp_app/features/player/presentation/short_feed_player_page.dart';
import 'package:yuansp_app/features/player/presentation/video_detail_player_page.dart';
import 'package:yuansp_app/features/search/presentation/search_page.dart';
import 'package:yuansp_app/features/settings/presentation/settings_page.dart';
import 'package:yuansp_app/features/sources/presentation/source_editor_page.dart';
import 'package:yuansp_app/features/sources/presentation/source_logs_page.dart';
import 'package:yuansp_app/features/sources/presentation/sources_page.dart';
import 'package:yuansp_app/features/toolbox/presentation/local_videos_page.dart';
import 'package:yuansp_app/features/toolbox/presentation/style_preview_page.dart';
import 'package:yuansp_app/features/toolbox/presentation/toolbox_page.dart';
import 'package:yuansp_app/shared/widgets/state_views.dart';

import 'responsive_shell.dart';

/// 全局应用路由实例 Provider（由 GoRouter 统一管理响应式外壳与独立子页面）。
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutePaths.home,
    redirect: (context, state) {
      // 支持 yuansp://import?url=... 或 yuansp://import?repo=... 深链唤醒
      final uri = state.uri;
      if (uri.scheme == 'yuansp' || uri.path == '/import') {
        final rawUrl = uri.queryParameters['url']?.trim();
        final repoUrl = uri.queryParameters['repo']?.trim();
        if (rawUrl != null && rawUrl.isNotEmpty) {
          return '${AppRoutePaths.sourceEditor}?importUrl=${Uri.encodeComponent(rawUrl)}';
        }
        if (repoUrl != null && repoUrl.isNotEmpty) {
          return '${AppRoutePaths.sources}?repo=${Uri.encodeComponent(repoUrl)}';
        }
        return AppRoutePaths.sources;
      }
      return null;
    },
    errorBuilder: (context, state) => _RouteFallbackPage(
      title: '页面不存在',
      message: '未找到对应路由路径：${state.uri}',
    ),
    routes: [
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) {
          return ResponsiveShell(
            currentPath: state.uri.path,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: AppRoutePaths.home,
            pageBuilder: (context, state) => NoTransitionPage<void>(
              key: state.pageKey,
              child: const HomePage(),
            ),
          ),
          GoRoute(
            path: AppRoutePaths.sources,
            pageBuilder: (context, state) => NoTransitionPage<void>(
              key: state.pageKey,
              child: const SourcesPage(),
            ),
          ),
          GoRoute(
            path: AppRoutePaths.toolbox,
            pageBuilder: (context, state) => NoTransitionPage<void>(
              key: state.pageKey,
              child: const ToolboxPage(),
            ),
          ),
          GoRoute(
            path: AppRoutePaths.library,
            pageBuilder: (context, state) => NoTransitionPage<void>(
              key: state.pageKey,
              child: const LibraryPage(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutePaths.settings,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: AppRoutePaths.detail,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<DetailRouteArgs>(state);
          if (args == null) {
            return const _RouteFallbackPage(
              title: '缺少影片参数',
              message: '未接收到有效的详情页播放参数，请从首页或书架重新进入。',
            );
          }
          return VideoDetailPlayerPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.shortFeed,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<ShortFeedRouteArgs>(state);
          if (args == null) {
            return const _RouteFallbackPage(
              title: '缺少短视频流参数',
              message: '未接收到有效的短视频播放列表参数，请从内容列表重新进入。',
            );
          }
          return ShortFeedPlayerPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.tag,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<TagListRouteArgs>(state);
          if (args == null) {
            return const _RouteFallbackPage(
              title: '缺少专题参数',
              message: '未接收到有效的专题或分类锚点参数，请从首页重新进入。',
            );
          }
          return TagListPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.creator,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<CreatorRouteArgs>(state);
          if (args == null) {
            return const _RouteFallbackPage(
              title: '缺少创作者参数',
              message: '未接收到有效的创作者信息参数，请从视频卡片重新点击进入。',
            );
          }
          return CreatorProfilePage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.search,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<SearchRouteArgs>(state);
          return SearchPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.sourceEditor,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<SourceEditorRouteArgs>(state);
          if (args != null) {
            return SourceEditorPage(args: args);
          }
          final importUrl = state.uri.queryParameters['importUrl']?.trim();
          if (importUrl != null && importUrl.isNotEmpty) {
            return SourceEditorPage(
              args: SourceEditorRouteArgs(
                initialManifest: SourceManifest(
                  id: 'import.pending',
                  name: '待解析外部源',
                  version: '2.0.0',
                  engineType: SourceEngineType.js,
                  scriptUrl: importUrl,
                  updateUrl: importUrl,
                ),
                initialRawContent: '// 待从链接拉取源内容：\n// $importUrl',
              ),
            );
          }
          return const SourceEditorPage();
        },
      ),
      GoRoute(
        path: AppRoutePaths.sourceLogs,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SourceLogsPage(),
      ),
      GoRoute(
        path: AppRoutePaths.stylePreview,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const StylePreviewPage(),
      ),
      GoRoute(
        path: AppRoutePaths.directPlay,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final args = _extractExtra<DirectPlayRouteArgs>(state);
          if (args == null) {
            return const _RouteFallbackPage(
              title: '缺少直链播放参数',
              message: '未接收到流媒体地址或本地文件参数，请从工具箱或本地视频列表重新打开。',
            );
          }
          return DirectPlayPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutePaths.localVideos,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const LocalVideosPage(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

/// 强类型安全提取路由透传参数。
T? _extractExtra<T>(GoRouterState state) {
  final extra = state.extra;
  return extra is T ? extra : null;
}

/// 路由参数缺失或无效路径时的友好兜底提示页。
class _RouteFallbackPage extends StatelessWidget {
  const _RouteFallbackPage({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final canPop = context.canPop();
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AppEmptyView(
        icon: Icons.explore_off_outlined,
        title: title,
        subtitle: message,
        actionLabel: '返回首页',
        onAction: () => context.go(AppRoutePaths.home),
        secondaryLabel: canPop ? '返回上一页' : null,
        onSecondaryAction: canPop ? () => context.pop() : null,
      ),
    );
  }
}
