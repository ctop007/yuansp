import 'package:ysp_engine/ysp_engine.dart';

/// 从剧集标题或 ID 中智能提取数字集序，确保第 2 集排在第 10 集之前。
int? extractEpisodeOrder(String episodeTitle, String episodeId) {
  final title = episodeTitle.trim();
  // 优先匹配常见剧集编号格式：第12集 / 第03话 / EP12 / E05 / 12
  final patterns = <RegExp>[
    RegExp(r'第\s*(\d+)\s*[集话回期讲幕部章节]?'),
    RegExp(r'(?:^|\b)(?:EP|E)\s*0*(\d+)(?:\b|$)', caseSensitive: false),
    RegExp(r'^\s*0*(\d+)\s*$'),
    RegExp(r'(\d+)'),
  ];
  for (final re in patterns) {
    final m = re.firstMatch(title);
    if (m != null) {
      final parsed = int.tryParse(m.group(1) ?? '');
      if (parsed != null) return parsed;
    }
  }
  final idMatch = RegExp(r'(?:ep|episode|_|-)\s*0*(\d+)\s*$', caseSensitive: false)
      .firstMatch(episodeId.trim());
  if (idMatch != null) {
    return int.tryParse(idMatch.group(1) ?? '');
  }
  return null;
}

/// 按 `(sourceId, videoId)` 聚合后的单部剧集离线缓存总览模型。
class MediaDownloadGroup {
  const MediaDownloadGroup({
    required this.sourceId,
    required this.videoId,
    required this.title,
    this.coverUrl,
    required this.episodes,
    required this.completedEpisodes,
    required this.activeEpisodes,
    required this.pausedEpisodes,
    required this.failedEpisodes,
    required this.overallProgress,
    required this.totalDownloadedBytes,
    required this.latestCreatedAt,
  });

  /// 所属源 ID。
  final String sourceId;

  /// 影片 ID。
  final String videoId;

  /// 剧集/影片名称。
  final String title;

  /// 封面资源字符串。
  final String? coverUrl;

  /// 该影片名下的全部剧集下载记录（已按集序升序排序）。
  final List<DownloadTaskRecord> episodes;

  /// 已完成缓存集数。
  final int completedEpisodes;

  /// 正在下载或排队中集数。
  final int activeEpisodes;

  /// 已暂停集数。
  final int pausedEpisodes;

  /// 下载失败集数。
  final int failedEpisodes;

  /// 整部剧平均缓存进度（0.0 ~ 1.0）。
  final double overallProgress;

  /// 已占用本地字节总和。
  final int totalDownloadedBytes;

  /// 该组任务中最新创建时间（用于列表排序）。
  final DateTime latestCreatedAt;

  /// 分组唯一复合键。
  String get key => '$sourceId::$videoId';

  /// 当前入库总集数。
  int get totalEpisodes => episodes.length;

  /// 是否全部入库分集都已缓存完毕。
  bool get isAllCompleted =>
      totalEpisodes > 0 && completedEpisodes == totalEpisodes;

  /// 是否至少包含 1 集已完成缓存。
  bool get hasCompleted => completedEpisodes > 0;

  /// 是否仍有活跃缓存任务（下载中或排队中）。
  bool get isActive => activeEpisodes > 0;

  /// 是否包含失败任务。
  bool get hasFailed => failedEpisodes > 0;

  /// 是否仅单集/正片。
  bool get isSingleEpisode =>
      totalEpisodes == 1 &&
      (episodes.first.episodeTitle.trim().isEmpty ||
          episodes.first.episodeTitle.trim() == '正片');

  /// 用于首页/发现页封面角标的精简状态标签。
  String get badgeLabel {
    if (isAllCompleted) {
      return totalEpisodes > 1 ? '已缓存 · $totalEpisodes集' : '已缓存';
    }
    if (isActive) {
      if (totalEpisodes > 1) {
        return '缓存中 $completedEpisodes/$totalEpisodes';
      }
      final pct = (overallProgress * 100).round().clamp(0, 99);
      return '缓存 $pct%';
    }
    if (hasCompleted) {
      return totalEpisodes > 1 ? '已缓存 $completedEpisodes/$totalEpisodes' : '已缓存';
    }
    if (hasFailed) {
      return '缓存失败';
    }
    if (pausedEpisodes > 0) {
      return '已暂停';
    }
    return '';
  }

  /// 生成用于详情标题栏与宫格卡底部的简洁集数/进度摘要。
  String get summaryLabel {
    if (isAllCompleted) {
      return totalEpisodes > 1 ? '共 $totalEpisodes 集 · 已缓存' : '已缓存';
    }
    final pct = (overallProgress * 100).round().clamp(0, 100);
    if (isActive) {
      return totalEpisodes > 1
          ? '$completedEpisodes/$totalEpisodes 集 · $pct%'
          : '缓存中 · $pct%';
    }
    if (pausedEpisodes > 0) {
      return totalEpisodes > 1
          ? '已暂停 $completedEpisodes/$totalEpisodes 集 · $pct%'
          : '已暂停 · $pct%';
    }
    if (hasFailed) {
      return totalEpisodes > 1
          ? '$completedEpisodes/$totalEpisodes 集 · $failedEpisodes集失败'
          : '缓存失败';
    }
    return '$completedEpisodes/$totalEpisodes 集';
  }
}

/// 将扁平下载任务列表按 `(sourceId, videoId)` 聚合并完成分集与分组排序。
List<MediaDownloadGroup> groupDownloadTasks(List<DownloadTaskRecord> tasks) {
  if (tasks.isEmpty) return const [];

  final buckets = <String, List<DownloadTaskRecord>>{};
  for (final task in tasks) {
    final key = '${task.sourceId}::${task.videoId}';
    buckets.putIfAbsent(key, () => <DownloadTaskRecord>[]).add(task);
  }

  final groups = <MediaDownloadGroup>[];
  for (final entry in buckets.entries) {
    final list = List<DownloadTaskRecord>.from(entry.value);
    list.sort((a, b) {
      final orderA = extractEpisodeOrder(a.episodeTitle, a.episodeId);
      final orderB = extractEpisodeOrder(b.episodeTitle, b.episodeId);
      if (orderA != null && orderB != null && orderA != orderB) {
        return orderA.compareTo(orderB);
      }
      return a.createdAt.compareTo(b.createdAt);
    });

    var completed = 0;
    var active = 0;
    var paused = 0;
    var failed = 0;
    var totalBytes = 0;
    var progressSum = 0.0;
    String? coverUrl;
    var latestAt = list.first.createdAt;
    var bestTitle = list.first.title;

    for (final t in list) {
      if ((coverUrl == null || coverUrl.trim().isEmpty) &&
          (t.coverUrl?.trim().isNotEmpty ?? false)) {
        coverUrl = t.coverUrl;
      }
      if (t.title.trim().isNotEmpty) {
        bestTitle = t.title;
      }
      if (t.createdAt.isAfter(latestAt)) {
        latestAt = t.createdAt;
      }
      totalBytes += t.downloadedBytes;
      switch (t.status) {
        case DownloadStatus.completed:
          completed++;
          progressSum += 1.0;
        case DownloadStatus.downloading:
        case DownloadStatus.queued:
          active++;
          progressSum += t.progress.clamp(0.0, 0.99);
        case DownloadStatus.paused:
          paused++;
          progressSum += t.progress.clamp(0.0, 0.99);
        case DownloadStatus.failed:
          failed++;
          progressSum += t.progress.clamp(0.0, 0.99);
      }
    }

    final overallProgress =
        list.isEmpty ? 0.0 : (progressSum / list.length).clamp(0.0, 1.0);

    groups.add(
      MediaDownloadGroup(
        sourceId: list.first.sourceId,
        videoId: list.first.videoId,
        title: bestTitle,
        coverUrl: coverUrl,
        episodes: List<DownloadTaskRecord>.unmodifiable(list),
        completedEpisodes: completed,
        activeEpisodes: active,
        pausedEpisodes: paused,
        failedEpisodes: failed,
        overallProgress: overallProgress,
        totalDownloadedBytes: totalBytes,
        latestCreatedAt: latestAt,
      ),
    );
  }

  // 正在下载中的剧集排在前面，其余按最新添加时间倒序排列
  groups.sort((a, b) {
    if (a.isActive != b.isActive) {
      return a.isActive ? -1 : 1;
    }
    return b.latestCreatedAt.compareTo(a.latestCreatedAt);
  });

  return groups;
}

/// 构建以 `sourceId::videoId` 为键的剧集缓存状态索引表（供全站封面角标 O(1) 查询）。
Map<String, MediaDownloadGroup> indexDownloadGroups(
  List<DownloadTaskRecord> tasks,
) {
  final groups = groupDownloadTasks(tasks);
  return {for (final g in groups) g.key: g};
}
