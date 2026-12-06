import 'json_helpers.dart';
import 'media_models.dart';

/// 语义化布局提示（取代旧版客户端侵入式的 24 项像素级 ItemStyleConfig）。
/// 客户端会根据当前设备屏幕宽度（手机 / 平板 / 桌面）自动映射为最合适的列数与圆角密度。
enum LayoutHint {
  /// 竖版海报网格（默认 2:3 比例，适合电影、剧集、动漫）。
  posterGrid,

  /// 横版缩略图网格（默认 16:9 比例，适合纪录片、短视频、vlog）。
  landscapeGrid,

  /// 自适应宽高比瀑布流（适合宽高比差异较大的短视频或摄影作品）。
  waterfall,

  /// 顶部轮播焦点横幅。
  bannerCarousel,

  /// 横向单行滑动推荐栏。
  horizontalRail,

  /// 竖屏短视频沉浸卡片。
  shortFeed,

  /// 紧凑文字/列表条目。
  compactList,
}

/// 通用页面路由与跳转锚点。
class PageTarget {
  const PageTarget({
    required this.type,
    required this.id,
    this.title,
    this.extra = const {},
  });

  /// 锚点类型，如 homeTabs / home / category / search / tag / creator / detail。
  final String type;

  /// 目标标识或分类 ID。
  final String id;

  /// 目标展示标题。
  final String? title;

  /// 扩展参数透传字典。
  final Map<String, dynamic> extra;

  factory PageTarget.fromJson(Map<String, dynamic> json) {
    return PageTarget(
      type: JsonHelpers.asString(json['type'], fallback: 'home'),
      id: JsonHelpers.asString(json['id']),
      title: JsonHelpers.asNullableString(json['title']),
      extra: JsonHelpers.asMap(json['extra']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'id': id,
      if (title != null) 'title': title,
      if (extra.isNotEmpty) 'extra': extra,
    };
  }
}

/// 单个筛选选项。
class FilterOption {
  const FilterOption({
    required this.label,
    required this.value,
  });

  /// 展示文案（如 2026 / 动作 / 日本）。
  final String label;

  /// 回传给源的参数值。
  final String value;

  factory FilterOption.fromJson(Map<String, dynamic> json) {
    return FilterOption(
      label: JsonHelpers.asString(json['label']),
      value: JsonHelpers.asString(json['value']),
    );
  }

  Map<String, dynamic> toJson() => {'label': label, 'value': value};
}

/// 一组分类筛选维度（如 年份 / 地区 / 排序）。
class FilterGroup {
  const FilterGroup({
    required this.key,
    required this.label,
    this.options = const [],
    this.defaultValue,
  });

  /// 筛选字段键名（如 year / area / sort）。
  final String key;

  /// 筛选分组标题。
  final String label;

  /// 可选项列表。
  final List<FilterOption> options;

  /// 默认选中值。
  final String? defaultValue;

  factory FilterGroup.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final parsed = <FilterOption>[];
    if (rawOptions is List) {
      for (final item in rawOptions) {
        if (item is Map) {
          parsed.add(FilterOption.fromJson(JsonHelpers.asMap(item)));
        }
      }
    }
    return FilterGroup(
      key: JsonHelpers.asString(json['key']),
      label: JsonHelpers.asString(json['label']),
      options: parsed,
      defaultValue: JsonHelpers.asNullableString(json['defaultValue']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'label': label,
      'options': options.map((e) => e.toJson()).toList(),
      if (defaultValue != null) 'defaultValue': defaultValue,
    };
  }
}

/// 源首页或专题页的顶部导航分类 Tab。
class CategoryTab {
  const CategoryTab({
    required this.id,
    required this.title,
    required this.target,
    this.filters = const [],
    this.layoutHint = LayoutHint.posterGrid,
  });

  /// Tab 标识。
  final String id;

  /// Tab 显示标题。
  final String title;

  /// 选中此 Tab 后用于拉取分页内容的路由锚点。
  final PageTarget target;

  /// 该分类支持的筛选条件组。
  final List<FilterGroup> filters;

  /// 默认排版建议。
  final LayoutHint layoutHint;

  factory CategoryTab.fromJson(Map<String, dynamic> json) {
    final rawFilters = json['filters'];
    final parsedFilters = <FilterGroup>[];
    if (rawFilters is List) {
      for (final item in rawFilters) {
        if (item is Map) {
          parsedFilters.add(FilterGroup.fromJson(JsonHelpers.asMap(item)));
        }
      }
    }
    final id = JsonHelpers.asString(json['id']);
    final title = JsonHelpers.asString(json['title']);
    return CategoryTab(
      id: id,
      title: title,
      target: json['target'] is Map
          ? PageTarget.fromJson(JsonHelpers.asMap(json['target']))
          : PageTarget(type: 'category', id: id, title: title),
      filters: parsedFilters,
      layoutHint: parseLayoutHint(json['layoutHint']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'target': target.toJson(),
      if (filters.isNotEmpty)
        'filters': filters.map((e) => e.toJson()).toList(),
      'layoutHint': layoutHint.name,
    };
  }
}

/// 通用视频内容条目模型（兼容长视频封面卡片与竖屏短视频卡片）。
class MediaItem {
  const MediaItem({
    required this.id,
    required this.sourceId,
    required this.title,
    this.subtitle,
    this.summary,
    this.cover,
    this.aspectRatio,
    this.badge,
    this.score,
    this.durationSec,
    this.durationText,
    this.likeCount,
    this.updatedAt,
    this.tags = const [],
    this.creatorId,
    this.creatorName,
    this.creatorAvatar,
    this.hasCreatorPage = false,
    this.playStream,
    this.detailTarget,
    this.nextTarget,
    this.canDownload = true,
    this.isShortVideo = false,
    this.extra = const {},
  });

  /// 视频在源内的唯一 ID。
  final String id;

  /// 所属源 ID。
  final String sourceId;

  /// 标题。
  final String title;

  /// 副标题（如更新至第12集 / 4K HDR）。
  final String? subtitle;

  /// 简短描述。
  final String? summary;

  /// 封面图片资源。
  final MediaResource? cover;

  /// 可选封面宽高比（用于瀑布流自适应占位，如 0.67 或 1.77）。
  final double? aspectRatio;

  /// 角标文本（如 4K / 完结 / 直播）。
  final String? badge;

  /// 评分文本（如 9.2）。
  final String? score;

  /// 时长（秒）。
  final int? durationSec;

  /// 格式化时长文本（如 12:34）。
  final String? durationText;

  /// 点赞/热度数。
  final int? likeCount;

  /// 更新时间描述。
  final String? updatedAt;

  /// 可点击标签列表。
  final List<PageTarget> tags;

  /// 创作者 ID。
  final String? creatorId;

  /// 创作者昵称。
  final String? creatorName;

  /// 创作者头像。
  final MediaResource? creatorAvatar;

  /// 是否可点击跳转创作者个人页。
  final bool hasCreatorPage;

  /// 直接绑定的播放流（短视频或直链电影可直接填充，跳过二次请求）。
  final PlayableStream? playStream;

  /// 若非空，点击后跳转长视频多线路详情页。
  final PageTarget? detailTarget;

  /// 若非空，点击后跳转二级标签/专题列表页。
  final PageTarget? nextTarget;

  /// 是否允许离线缓存。
  final bool canDownload;

  /// 是否优先作为短视频沉浸流播放。
  final bool isShortVideo;

  /// 扩展透传数据。
  final Map<String, dynamic> extra;

  factory MediaItem.fromJson(
    Map<String, dynamic> json, {
    String fallbackSourceId = '',
  }) {
    final rawTags = json['tags'];
    final parsedTags = <PageTarget>[];
    if (rawTags is List) {
      for (final tag in rawTags) {
        if (tag is Map) {
          parsedTags.add(PageTarget.fromJson(JsonHelpers.asMap(tag)));
        } else if (tag is String && tag.trim().isNotEmpty) {
          parsedTags.add(PageTarget(type: 'tag', id: tag, title: tag));
        }
      }
    }

    return MediaItem(
      id: JsonHelpers.asString(json['id'] ?? json['videoId']),
      sourceId: JsonHelpers.asString(
        json['sourceId'],
        fallback: fallbackSourceId,
      ),
      title: JsonHelpers.asString(json['title']),
      subtitle: JsonHelpers.asNullableString(json['subtitle'] ?? json['info']),
      summary: JsonHelpers.asNullableString(json['summary']),
      cover: json['cover'] != null ? MediaResource.fromJson(json['cover']) : null,
      aspectRatio: JsonHelpers.asNullableDouble(json['aspectRatio']),
      badge: JsonHelpers.asNullableString(json['badge']),
      score: JsonHelpers.asNullableString(json['score']),
      durationSec: JsonHelpers.asNullableInt(json['durationSec'] ?? json['duration']),
      durationText: JsonHelpers.asNullableString(
        json['durationText'] ?? json['durationStr'],
      ),
      likeCount: JsonHelpers.asNullableInt(json['likeCount']),
      updatedAt: JsonHelpers.asNullableString(
        json['updatedAt'] ?? json['updateAt'],
      ),
      tags: parsedTags,
      creatorId: JsonHelpers.asNullableString(
        json['creatorId'] ?? json['userId'],
      ),
      creatorName: JsonHelpers.asNullableString(
        json['creatorName'] ?? json['userName'],
      ),
      creatorAvatar: json['creatorAvatar'] != null
          ? MediaResource.fromJson(json['creatorAvatar'])
          : (json['userAvatar'] != null
                ? MediaResource.fromJson(json['userAvatar'])
                : null),
      hasCreatorPage: JsonHelpers.asBool(
        json['hasCreatorPage'] ?? json['hasWorkPage'],
      ),
      playStream: json['playStream'] != null
          ? PlayableStream.fromJson(json['playStream'])
          : (json['playUrl'] != null
                ? PlayableStream.fromJson(json['playUrl'])
                : null),
      detailTarget: json['detailTarget'] is Map
          ? PageTarget.fromJson(JsonHelpers.asMap(json['detailTarget']))
          : null,
      nextTarget: json['nextTarget'] is Map
          ? PageTarget.fromJson(JsonHelpers.asMap(json['nextTarget']))
          : null,
      canDownload: JsonHelpers.asBool(
        json['canDownload'] ?? json['hasDownload'],
        fallback: true,
      ),
      isShortVideo: JsonHelpers.asBool(json['isShortVideo']),
      extra: JsonHelpers.asMap(json['extra']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sourceId': sourceId,
      'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (summary != null) 'summary': summary,
      if (cover != null) 'cover': cover!.toJson(),
      if (aspectRatio != null) 'aspectRatio': aspectRatio,
      if (badge != null) 'badge': badge,
      if (score != null) 'score': score,
      if (durationSec != null) 'durationSec': durationSec,
      if (durationText != null) 'durationText': durationText,
      if (likeCount != null) 'likeCount': likeCount,
      if (updatedAt != null) 'updatedAt': updatedAt,
      if (tags.isNotEmpty) 'tags': tags.map((e) => e.toJson()).toList(),
      if (creatorId != null) 'creatorId': creatorId,
      if (creatorName != null) 'creatorName': creatorName,
      if (creatorAvatar != null) 'creatorAvatar': creatorAvatar!.toJson(),
      'hasCreatorPage': hasCreatorPage,
      if (playStream != null) 'playStream': playStream!.toJson(),
      if (detailTarget != null) 'detailTarget': detailTarget!.toJson(),
      if (nextTarget != null) 'nextTarget': nextTarget!.toJson(),
      'canDownload': canDownload,
      'isShortVideo': isShortVideo,
      if (extra.isNotEmpty) 'extra': extra,
    };
  }
}

/// 列表页中的单个内容分区区块（支持独立标题栏、布局样式与“查看更多”跳转）。
class ContentSection {
  const ContentSection({
    required this.id,
    this.title,
    this.layoutHint = LayoutHint.posterGrid,
    this.moreTarget,
    this.items = const [],
    this.cacheTtlSec = 0,
  });

  /// 分区标识。
  final String id;

  /// 分区标题（为空时不渲染标题头）。
  final String? title;

  /// 分区语义排版类型。
  final LayoutHint layoutHint;

  /// 点击“更多”跳转的锚点。
  final PageTarget? moreTarget;

  /// 该分区包含的内容卡片列表。
  final List<MediaItem> items;

  /// 该分区数据缓存秒数，0 表示不缓存。
  final int cacheTtlSec;

  factory ContentSection.fromJson(
    Map<String, dynamic> json, {
    String fallbackSourceId = '',
  }) {
    final rawItems = json['items'];
    final parsedItems = <MediaItem>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          parsedItems.add(
            MediaItem.fromJson(
              JsonHelpers.asMap(item),
              fallbackSourceId: fallbackSourceId,
            ),
          );
        }
      }
    }
    return ContentSection(
      id: JsonHelpers.asString(json['id'], fallback: 'default'),
      title: JsonHelpers.asNullableString(json['title']),
      layoutHint: parseLayoutHint(json['layoutHint']),
      moreTarget: json['moreTarget'] is Map
          ? PageTarget.fromJson(JsonHelpers.asMap(json['moreTarget']))
          : null,
      items: parsedItems,
      cacheTtlSec: JsonHelpers.asInt(json['cacheTtlSec']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (title != null) 'title': title,
      'layoutHint': layoutHint.name,
      if (moreTarget != null) 'moreTarget': moreTarget!.toJson(),
      'items': items.map((e) => e.toJson()).toList(),
      'cacheTtlSec': cacheTtlSec,
    };
  }
}

/// 统一分页响应结构。
class ContentPage {
  const ContentPage({
    this.sections = const [],
    this.hasMore = false,
    this.nextPage,
    this.filters = const [],
    this.searchOnlyHint = false,
  });

  /// 本页包含的内容分区集合。
  final List<ContentSection> sections;

  /// 是否还有下一页。
  final bool hasMore;

  /// 下一页页码提示。
  final int? nextPage;

  /// 当前页可附加的动态筛选项。
  final List<FilterGroup> filters;

  /// 若为 true，提示 UI 当前源无首页浏览流、请直接引导用户使用搜索功能。
  final bool searchOnlyHint;

  /// 扁平化所有分区的视频卡片。
  List<MediaItem> get allItems =>
      sections.expand((section) => section.items).toList(growable: false);

  factory ContentPage.fromJson(
    Map<String, dynamic> json, {
    String fallbackSourceId = '',
  }) {
    final rawSections = json['sections'];
    final parsedSections = <ContentSection>[];
    if (rawSections is List) {
      for (final sec in rawSections) {
        if (sec is Map) {
          parsedSections.add(
            ContentSection.fromJson(
              JsonHelpers.asMap(sec),
              fallbackSourceId: fallbackSourceId,
            ),
          );
        }
      }
    }

    final rawFilters = json['filters'];
    final parsedFilters = <FilterGroup>[];
    if (rawFilters is List) {
      for (final item in rawFilters) {
        if (item is Map) {
          parsedFilters.add(FilterGroup.fromJson(JsonHelpers.asMap(item)));
        }
      }
    }

    return ContentPage(
      sections: parsedSections,
      hasMore: JsonHelpers.asBool(json['hasMore']),
      nextPage: JsonHelpers.asNullableInt(json['nextPage']),
      filters: parsedFilters,
      searchOnlyHint: JsonHelpers.asBool(json['searchOnlyHint']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sections': sections.map((e) => e.toJson()).toList(),
      'hasMore': hasMore,
      if (nextPage != null) 'nextPage': nextPage,
      if (filters.isNotEmpty)
        'filters': filters.map((e) => e.toJson()).toList(),
      'searchOnlyHint': searchOnlyHint,
    };
  }
}

/// 单个剧集或分P条目。
class EpisodeItem {
  const EpisodeItem({
    required this.id,
    required this.title,
    this.stream,
    this.durationSec,
    this.index = 0,
  });

  /// 剧集 ID（传给 resolvePlayStream 用于延迟解析）。
  final String id;

  /// 剧集显示名称（如 第01集 / 1080P正片）。
  final String title;

  /// 已包含的流信息（若不为空则无需再次联网解析）。
  final PlayableStream? stream;

  /// 单集时长（秒）。
  final int? durationSec;

  /// 排序序号。
  final int index;

  factory EpisodeItem.fromJson(Map<String, dynamic> json) {
    return EpisodeItem(
      id: JsonHelpers.asString(json['id'] ?? json['vid']),
      title: JsonHelpers.asString(json['title'], fallback: '正片'),
      stream: json['stream'] != null
          ? PlayableStream.fromJson(json['stream'])
          : (json['playerUrl'] != null
                ? PlayableStream.fromJson(json['playerUrl'])
                : null),
      durationSec: JsonHelpers.asNullableInt(json['durationSec']),
      index: JsonHelpers.asInt(json['index']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      if (stream != null) 'stream': stream!.toJson(),
      if (durationSec != null) 'durationSec': durationSec,
      'index': index,
    };
  }
}

/// 单条播放线路（支持多线路切换/换源）。
class PlayRoute {
  const PlayRoute({
    required this.id,
    required this.name,
    this.episodes = const [],
  });

  /// 线路 ID。
  final String id;

  /// 线路展示名称（如 官方直链 / 高清线路 / 备选线路）。
  final String name;

  /// 该线路下的剧集列表。
  final List<EpisodeItem> episodes;

  factory PlayRoute.fromJson(Map<String, dynamic> json) {
    final rawEpisodes = json['episodes'];
    final parsed = <EpisodeItem>[];
    if (rawEpisodes is List) {
      for (var i = 0; i < rawEpisodes.length; i++) {
        final item = rawEpisodes[i];
        if (item is Map) {
          final ep = EpisodeItem.fromJson(JsonHelpers.asMap(item));
          parsed.add(
            EpisodeItem(
              id: ep.id,
              title: ep.title,
              stream: ep.stream,
              durationSec: ep.durationSec,
              index: ep.index == 0 ? i : ep.index,
            ),
          );
        }
      }
    }
    return PlayRoute(
      id: JsonHelpers.asString(json['id'], fallback: 'route_0'),
      name: JsonHelpers.asString(json['name'] ?? json['title'], fallback: '默认线路'),
      episodes: parsed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'episodes': episodes.map((e) => e.toJson()).toList(),
    };
  }
}

/// 长视频完整详情页数据模型。
class VideoDetail {
  const VideoDetail({
    required this.id,
    required this.sourceId,
    required this.title,
    this.cover,
    this.score,
    this.year,
    this.region,
    this.tags = const [],
    this.actors = const [],
    this.directors = const [],
    this.summary = '',
    this.remarks,
    this.originName,
    this.originUrl,
    this.routes = const [],
    this.recommendations = const [],
    this.danmakuUrl,
  });

  /// 视频唯一 ID。
  final String id;

  /// 所属源 ID。
  final String sourceId;

  /// 影片标题。
  final String title;

  /// 海报封面。
  final MediaResource? cover;

  /// 评分文本。
  final String? score;

  /// 年份。
  final String? year;

  /// 地区。
  final String? region;

  /// 类型标签列表。
  final List<String> tags;

  /// 主演列表。
  final List<String> actors;

  /// 导演列表。
  final List<String> directors;

  /// 完整剧情简介。
  final String summary;

  /// 更新状态备注（如 已完结 / 更新至第8集）。
  final String? remarks;

  /// 来源站点名称。
  final String? originName;

  /// 来源原始页面链接。
  final String? originUrl;

  /// 多条播放线路集合。
  final List<PlayRoute> routes;

  /// 相关推荐影片。
  final List<MediaItem> recommendations;

  /// 默认弹幕地址。
  final String? danmakuUrl;

  factory VideoDetail.fromJson(
    Map<String, dynamic> json, {
    String fallbackSourceId = '',
  }) {
    final rawRoutes = json['routes'];
    final parsedRoutes = <PlayRoute>[];
    if (rawRoutes is List) {
      for (final r in rawRoutes) {
        if (r is Map) {
          parsedRoutes.add(PlayRoute.fromJson(JsonHelpers.asMap(r)));
        }
      }
    }
    final rawRecs = json['recommendations'];
    final parsedRecs = <MediaItem>[];
    if (rawRecs is List) {
      for (final rec in rawRecs) {
        if (rec is Map) {
          parsedRecs.add(
            MediaItem.fromJson(
              JsonHelpers.asMap(rec),
              fallbackSourceId: fallbackSourceId,
            ),
          );
        }
      }
    }

    return VideoDetail(
      id: JsonHelpers.asString(json['id']),
      sourceId: JsonHelpers.asString(
        json['sourceId'],
        fallback: fallbackSourceId,
      ),
      title: JsonHelpers.asString(json['title']),
      cover: json['cover'] != null ? MediaResource.fromJson(json['cover']) : null,
      score: JsonHelpers.asNullableString(json['score']),
      year: JsonHelpers.asNullableString(json['year']),
      region: JsonHelpers.asNullableString(json['region']),
      tags: JsonHelpers.asStringList(json['tags']),
      actors: JsonHelpers.asStringList(json['actors']),
      directors: JsonHelpers.asStringList(json['directors']),
      summary: JsonHelpers.asString(json['summary'] ?? json['detail']),
      remarks: JsonHelpers.asNullableString(json['remarks'] ?? json['infoShort']),
      originName: JsonHelpers.asNullableString(
        json['originName'] ?? json['resolveFromTitle'],
      ),
      originUrl: JsonHelpers.asNullableString(
        json['originUrl'] ?? json['resolveFromUrl'],
      ),
      routes: parsedRoutes,
      recommendations: parsedRecs,
      danmakuUrl: JsonHelpers.asNullableString(json['danmakuUrl']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sourceId': sourceId,
      'title': title,
      if (cover != null) 'cover': cover!.toJson(),
      if (score != null) 'score': score,
      if (year != null) 'year': year,
      if (region != null) 'region': region,
      if (tags.isNotEmpty) 'tags': tags,
      if (actors.isNotEmpty) 'actors': actors,
      if (directors.isNotEmpty) 'directors': directors,
      'summary': summary,
      if (remarks != null) 'remarks': remarks,
      if (originName != null) 'originName': originName,
      if (originUrl != null) 'originUrl': originUrl,
      'routes': routes.map((e) => e.toJson()).toList(),
      if (recommendations.isNotEmpty)
        'recommendations': recommendations.map((e) => e.toJson()).toList(),
      if (danmakuUrl != null) 'danmakuUrl': danmakuUrl,
    };
  }
}

/// 创作者个人资料模型。
class CreatorProfile {
  const CreatorProfile({
    required this.id,
    required this.name,
    this.avatar,
    this.bio = '',
    this.banner,
    this.videoCount = 0,
    this.followerCount = 0,
    this.followingCount = 0,
  });

  /// 创作者 ID。
  final String id;

  /// 昵称。
  final String name;

  /// 头像。
  final MediaResource? avatar;

  /// 简介。
  final String bio;

  /// 主页背景图。
  final MediaResource? banner;

  /// 作品数量。
  final int videoCount;

  /// 粉丝数量。
  final int followerCount;

  /// 关注数量。
  final int followingCount;

  factory CreatorProfile.fromJson(Map<String, dynamic> json) {
    return CreatorProfile(
      id: JsonHelpers.asString(json['id']),
      name: JsonHelpers.asString(json['name'], fallback: '创作者'),
      avatar: json['avatar'] != null
          ? MediaResource.fromJson(json['avatar'])
          : (json['cover'] != null ? MediaResource.fromJson(json['cover']) : null),
      bio: JsonHelpers.asString(json['bio'] ?? json['intro']),
      banner: json['banner'] != null ? MediaResource.fromJson(json['banner']) : null,
      videoCount: JsonHelpers.asInt(json['videoCount']),
      followerCount: JsonHelpers.asInt(json['followerCount'] ?? json['fanCount']),
      followingCount: JsonHelpers.asInt(
        json['followingCount'] ?? json['focusCount'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      if (avatar != null) 'avatar': avatar!.toJson(),
      'bio': bio,
      if (banner != null) 'banner': banner!.toJson(),
      'videoCount': videoCount,
      'followerCount': followerCount,
      'followingCount': followingCount,
    };
  }
}

/// 将字符串安全解析为语义化布局枚举。
LayoutHint parseLayoutHint(Object? raw) {
  final normalized = JsonHelpers.asString(raw, fallback: 'posterGrid')
      .trim()
      .toLowerCase();
  return switch (normalized) {
    'postergrid' || 'poster_grid' || 'poster' => LayoutHint.posterGrid,
    'landscapegrid' || 'landscape_grid' || 'landscape' => LayoutHint.landscapeGrid,
    'waterfall' => LayoutHint.waterfall,
    'bannercarousel' || 'banner_carousel' || 'banner' => LayoutHint.bannerCarousel,
    'horizontalrail' || 'horizontal_rail' || 'rail' => LayoutHint.horizontalRail,
    'shortfeed' || 'short_feed' || 'short' => LayoutHint.shortFeed,
    'compactlist' || 'compact_list' || 'list' => LayoutHint.compactList,
    _ => LayoutHint.posterGrid,
  };
}
