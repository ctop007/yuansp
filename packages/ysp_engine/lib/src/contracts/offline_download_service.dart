import 'package:ysp_protocol/ysp_protocol.dart';

/// 离线下载任务状态枚举。
enum DownloadStatus {
  /// 排队等待中。
  queued,

  /// 正在下载分片或主体流。
  downloading,

  /// 已暂停。
  paused,

  /// 已完成并可离线播放。
  completed,

  /// 下载失败等待重试。
  failed,
}

/// 发起离线缓存的请求参数。
class DownloadRequest {
  const DownloadRequest({
    required this.sourceId,
    required this.videoId,
    this.episodeId = '',
    required this.title,
    this.episodeTitle = '',
    this.coverUrl,
    required this.stream,
  });

  /// 源 ID。
  final String sourceId;

  /// 影片 ID。
  final String videoId;

  /// 剧集 ID。
  final String episodeId;

  /// 影片标题。
  final String title;

  /// 剧集名称。
  final String episodeTitle;

  /// 封面 URL。
  final String? coverUrl;

  /// 待缓存流配置。
  final PlayableStream stream;
}

/// 离线缓存任务实时状态记录。
class DownloadTaskRecord {
  const DownloadTaskRecord({
    required this.taskId,
    required this.sourceId,
    required this.videoId,
    this.episodeId = '',
    required this.title,
    this.episodeTitle = '',
    this.coverUrl,
    required this.sourceUrl,
    this.localPath,
    required this.status,
    this.progress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.totalSegments = 0,
    this.completedSegments = 0,
    this.errorMessage,
    required this.createdAt,
  });

  /// 任务唯一 ID。
  final String taskId;

  /// 源 ID。
  final String sourceId;

  /// 视频 ID。
  final String videoId;

  /// 剧集 ID。
  final String episodeId;

  /// 影片标题。
  final String title;

  /// 剧集标题。
  final String episodeTitle;

  /// 封面地址。
  final String? coverUrl;

  /// 原始远程流地址。
  final String sourceUrl;

  /// 完成后本地可播放入口路径（本地 .mp4 或已本地化的 .m3u8）。
  final String? localPath;

  /// 当前状态。
  final DownloadStatus status;

  /// 0.0 ~ 1.0 进度比例。
  final double progress;

  /// 已下载字节数。
  final int downloadedBytes;

  /// 预估或总字节数。
  final int totalBytes;

  /// HLS 总分片数。
  final int totalSegments;

  /// HLS 已完成分片数。
  final int completedSegments;

  /// 失败原因。
  final String? errorMessage;

  /// 创建时间。
  final DateTime createdAt;

  DownloadTaskRecord copyWith({
    String? sourceUrl,
    String? localPath,
    DownloadStatus? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    int? totalSegments,
    int? completedSegments,
    String? errorMessage,
  }) {
    return DownloadTaskRecord(
      taskId: taskId,
      sourceId: sourceId,
      videoId: videoId,
      episodeId: episodeId,
      title: title,
      episodeTitle: episodeTitle,
      coverUrl: coverUrl,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      localPath: localPath ?? this.localPath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      totalSegments: totalSegments ?? this.totalSegments,
      completedSegments: completedSegments ?? this.completedSegments,
      errorMessage: errorMessage,
      createdAt: createdAt,
    );
  }
}

/// 离线缓存占用存储统计。
class StorageUsageInfo {
  const StorageUsageInfo({
    required this.usedBytes,
    required this.taskCount,
    required this.completedCount,
  });

  /// 已使用缓存字节数。
  final int usedBytes;

  /// 总任务数。
  final int taskCount;

  /// 已完成任务数。
  final int completedCount;
}

/// 离线下载管理服务契约。
abstract class OfflineDownloadService {
  /// 实时任务列表变更流。
  Stream<List<DownloadTaskRecord>> get tasksStream;

  /// 当前任务列表快照。
  List<DownloadTaskRecord> get currentTasks;

  /// 将下载请求加入队列。
  Future<DownloadTaskRecord> enqueue(DownloadRequest request);

  /// 批量将整部剧或多个剧集下载请求按正序加入队列。
  Future<List<DownloadTaskRecord>> enqueueBatch(List<DownloadRequest> requests);

  /// 暂停指定任务。
  Future<void> pause(String taskId);

  /// 恢复已暂停任务。
  Future<void> resume(String taskId);

  /// 重试失败任务。
  Future<void> retry(String taskId);

  /// 删除任务及可选本地文件。
  Future<void> delete(String taskId, {bool deleteFiles = true});

  /// 暂停指定影片下的全部未完成剧集任务。
  Future<void> pauseGroup(String sourceId, String videoId);

  /// 恢复指定影片下所有已暂停或失败的剧集任务。
  Future<void> resumeGroup(String sourceId, String videoId);

  /// 删除指定影片下的全部离线缓存任务及本地文件。
  Future<void> deleteGroup(
    String sourceId,
    String videoId, {
    bool deleteFiles = true,
  });

  /// 查询指定影片关联的所有缓存任务快照。
  List<DownloadTaskRecord> getTasksForMedia(String sourceId, String videoId);

  /// 全部暂停。
  Future<void> pauseAll();

  /// 全部开始。
  Future<void> resumeAll();

  /// 查询离线缓存占用空间。
  Future<StorageUsageInfo> getStorageUsage();

  /// 查找指定影片（或剧集）已完成的本地缓存路径，未命中返回 null。
  String? getCompletedLocalPath(
    String sourceId,
    String videoId, {
    String? episodeId,
  });

  /// 动态调整并发下载数（1~8）。
  void updateMaxConcurrent(int maxConcurrent);

  /// 释放下载器资源。
  Future<void> dispose();
}
