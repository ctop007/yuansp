import 'package:ysp_protocol/ysp_protocol.dart';

/// 全局路由路径常量（供响应式导航壳、首页、源商店、播放器与工具箱统一引用）。
abstract final class AppRoutePaths {
  /// 首页浏览流。
  static const String home = '/';

  /// 源管理与 GitHub 源商店。
  static const String sources = '/sources';

  /// 视频工具箱与离线缓存管理。
  static const String toolbox = '/toolbox';

  /// 收藏书架与观看历史。
  static const String library = '/library';

  /// 应用偏好与更新设置。
  static const String settings = '/settings';

  /// 长视频多线路详情播放页。
  static const String detail = '/detail';

  /// 抖音式竖屏短视频上下滑沉浸播放页。
  static const String shortFeed = '/short-feed';

  /// 二级标签 / 分类 / 专题列表页。
  static const String tag = '/tag';

  /// 创作者个人主页与作品集。
  static const String creator = '/creator';

  /// 单源与跨源并发聚合搜索页。
  static const String search = '/search';

  /// YSP 源编辑器与免保存沙盒试运行页。
  static const String sourceEditor = '/source-editor';

  /// 源运行时实时日志控制台。
  static const String sourceLogs = '/source-logs';

  /// 响应式排版布局预览工坊。
  static const String stylePreview = '/style-preview';

  /// 自定义流媒体直链播放页。
  static const String directPlay = '/direct-play';

  /// 本地相册/文件视频浏览器。
  static const String localVideos = '/local-videos';
}

/// 长视频详情播放页传参。
class DetailRouteArgs {
  const DetailRouteArgs({
    required this.source,
    required this.target,
    this.item,
    this.initialEpisodeId,
    this.initialRouteIndex,
    this.initialPositionMs,
  });

  /// 所属源清单。
  final SourceManifest source;

  /// 详情页请求锚点。
  final PageTarget target;

  /// 原始列表条目（用于快速显示标题/封面占位与写入历史/收藏）。
  final MediaItem? item;

  /// 断点续播指定的剧集 ID。
  final String? initialEpisodeId;

  /// 断点续播指定的线路索引。
  final int? initialRouteIndex;

  /// 断点续播起始毫秒位置。
  final int? initialPositionMs;
}

/// 短视频上下滑沉浸流播放页传参。
class ShortFeedRouteArgs {
  const ShortFeedRouteArgs({
    required this.source,
    required this.items,
    this.initialIndex = 0,
    this.moreTarget,
  });

  /// 所属源清单。
  final SourceManifest source;

  /// 视频列表。
  final List<MediaItem> items;

  /// 起始播放索引。
  final int initialIndex;

  /// 触底加载更多时使用的分页锚点。
  final PageTarget? moreTarget;
}

/// 二级标签 / 专题列表页传参（也可用于源编辑试运行预览）。
class TagListRouteArgs {
  const TagListRouteArgs({
    required this.source,
    required this.target,
    this.isSandboxPreview = false,
  });

  /// 所属或试运行中的源清单。
  final SourceManifest source;

  /// 目标页面锚点。
  final PageTarget target;

  /// 是否属于免保存沙盒试运行模式。
  final bool isSandboxPreview;
}

/// 创作者个人作品页传参。
class CreatorRouteArgs {
  const CreatorRouteArgs({
    required this.source,
    required this.creatorId,
    this.creatorName,
    this.creatorAvatar,
  });

  /// 所属源清单。
  final SourceManifest source;

  /// 创作者 ID。
  final String creatorId;

  /// 预设展示昵称。
  final String? creatorName;

  /// 预设头像资源。
  final MediaResource? creatorAvatar;
}

/// 源编辑器页面传参。
class SourceEditorRouteArgs {
  const SourceEditorRouteArgs({
    this.initialManifest,
    this.initialRawContent,
  });

  /// 已有待编辑的源清单。
  final SourceManifest? initialManifest;

  /// 原始文本内容（JSON / JS / M3U）。
  final String? initialRawContent;
}

/// 直链或本地视频独立播放传参。
class DirectPlayRouteArgs {
  const DirectPlayRouteArgs({
    required this.title,
    required this.stream,
    this.subtitle,
  });

  /// 播放标题。
  final String title;

  /// 流配置对象。
  final PlayableStream stream;

  /// 副标题信息。
  final String? subtitle;
}

/// 搜索页传参。
class SearchRouteArgs {
  const SearchRouteArgs({
    this.initialKeyword,
    this.initialSourceId,
  });

  /// 初始搜索词。
  final String? initialKeyword;

  /// 指定默认单源 ID。
  final String? initialSourceId;
}
