import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ysp_engine/ysp_engine.dart';

/// 离线缓存 Android 前台服务桥接器：
/// 自动监听下载任务队列，在存在下载中或排队中任务时启动/更新 Android 前台服务，
/// 确保息屏与切换后台后剧集缓存不被系统杀掉；队列清空或暂停后自动退出前台服务。
class DownloadForegroundBridge {
  DownloadForegroundBridge(
    this._downloadService, {
    MethodChannel? channel,
    bool Function()? androidPlatformCheck,
  })  : _channel =
            channel ?? const MethodChannel('io.github.yuansp/download_foreground'),
        _isAndroidOverride = androidPlatformCheck {
    if (_isSupported) {
      _channel.setMethodCallHandler(_handleNativeCall);
      _subscription = _downloadService.tasksStream.listen(_onTasksChanged);
      // 检查恢复启动时是否已经存在活跃排队任务
      if (_hasActiveTasks(_downloadService.currentTasks)) {
        _onTasksChanged(_downloadService.currentTasks);
      }
    }
  }

  final OfflineDownloadService _downloadService;
  final MethodChannel _channel;
  final bool Function()? _isAndroidOverride;

  StreamSubscription<List<DownloadTaskRecord>>? _subscription;
  Timer? _throttleTimer;
  List<DownloadTaskRecord> _latestTasks = const [];
  bool _permissionRequested = false;
  bool _serviceActive = false;
  bool _pushing = false;
  bool _disposed = false;
  DateTime _lastPushAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _isSupported =>
      !kIsWeb && (_isAndroidOverride?.call() ?? Platform.isAndroid);

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'pauseAll') {
      await _downloadService.pauseAll();
    }
    return null;
  }

  static bool _hasActiveTasks(List<DownloadTaskRecord> tasks) {
    for (final t in tasks) {
      if (t.status == DownloadStatus.downloading ||
          t.status == DownloadStatus.queued) {
        return true;
      }
    }
    return false;
  }

  void _onTasksChanged(List<DownloadTaskRecord> tasks) {
    if (_disposed || !_isSupported) return;
    _latestTasks = tasks;

    final activeNow = _hasActiveTasks(tasks);
    if (!activeNow) {
      _throttleTimer?.cancel();
      _throttleTimer = null;
      if (_serviceActive || _pushing) {
        _serviceActive = false;
        unawaited(_stopServiceSafely());
      }
      return;
    }

    final elapsedMs = DateTime.now().difference(_lastPushAt).inMilliseconds;
    // 刚从空闲转活跃或距上次刷新超过 450ms 时立即同步通知，其余节流合批
    if (!_serviceActive || elapsedMs >= 450) {
      _throttleTimer?.cancel();
      _throttleTimer = null;
      unawaited(_pushForegroundNotification());
    } else {
      _throttleTimer ??= Timer(Duration(milliseconds: 450 - elapsedMs), () {
        _throttleTimer = null;
        if (!_disposed && _hasActiveTasks(_latestTasks)) {
          unawaited(_pushForegroundNotification());
        }
      });
    }
  }

  Future<void> _pushForegroundNotification() async {
    if (_disposed || !_isSupported || _pushing) return;
    if (!_hasActiveTasks(_latestTasks)) return;

    _pushing = true;
    try {
      if (!_permissionRequested) {
        _permissionRequested = true;
        try {
          await _channel.invokeMethod<bool>('requestNotificationPermission');
        } catch (_) {
          // 忽略权限通道未注册或测试环境异常
        }
      }
      // 权限弹窗或异步等待期间若队列已经全部完成或暂停，绝不再错误拉起前台服务
      final latestSnapshot = _latestTasks;
      if (_disposed || !_hasActiveTasks(latestSnapshot)) {
        if (_serviceActive) {
          _serviceActive = false;
          await _stopServiceSafely();
        }
        return;
      }

      _lastPushAt = DateTime.now();
      final payload = _buildNotificationPayload(latestSnapshot);
      _serviceActive = true;
      try {
        await _channel.invokeMethod<bool>('startOrUpdate', payload);
      } catch (_) {
        // 测试或特定定制系统异常时静默降级
      }

      // 调用 startOrUpdate 异步返回瞬间再次兜底检查队列状态，防止最后一毫秒状态竞态残留通知
      if (!_disposed && !_hasActiveTasks(_latestTasks) && _serviceActive) {
        _serviceActive = false;
        await _stopServiceSafely();
      }
    } finally {
      _pushing = false;
    }
  }

  Map<String, dynamic> _buildNotificationPayload(List<DownloadTaskRecord> tasks) {
    final activeTasks = tasks
        .where(
          (t) =>
              t.status == DownloadStatus.downloading ||
              t.status == DownloadStatus.queued,
        )
        .toList();

    final downloadingTasks = activeTasks
        .where((t) => t.status == DownloadStatus.downloading)
        .toList();
    final primaryTask =
        downloadingTasks.isNotEmpty ? downloadingTasks.first : activeTasks.first;

    // 统计与当前主力剧集同组的所有分集完成进度
    final sameGroup = tasks
        .where(
          (t) =>
              t.sourceId == primaryTask.sourceId &&
              t.videoId == primaryTask.videoId,
        )
        .toList();
    final groupTotal = sameGroup.length;
    final groupDone =
        sameGroup.where((t) => t.status == DownloadStatus.completed).length;

    double groupProgressSum = 0;
    for (final t in sameGroup) {
      if (t.status == DownloadStatus.completed) {
        groupProgressSum += 1.0;
      } else {
        groupProgressSum += t.progress.clamp(0.0, 1.0);
      }
    }
    final groupProgressPct = groupTotal > 0
        ? ((groupProgressSum / groupTotal) * 100).round().clamp(0, 100)
        : (primaryTask.progress * 100).round().clamp(0, 100);

    final activeGroupKeys = <String>{
      for (final t in activeTasks) '${t.sourceId}::${t.videoId}',
    };

    final epSuffix = primaryTask.episodeTitle.trim().isNotEmpty &&
            primaryTask.episodeTitle.trim() != '正片'
        ? ' · ${primaryTask.episodeTitle.trim()}'
        : '';
    final title = activeGroupKeys.length > 1
        ? '正在后台缓存《${primaryTask.title}》等 ${activeGroupKeys.length} 部剧'
        : '正在后台缓存《${primaryTask.title}》$epSuffix';

    final content = groupTotal > 1
        ? '已完成 $groupDone/$groupTotal 集（总进度 $groupProgressPct% · 队列剩余 ${activeTasks.length} 集）'
        : '当前进度 $groupProgressPct% · 后台保活中';

    return <String, dynamic>{
      'title': title,
      'content': content,
      'progress': groupProgressPct,
      'indeterminate': groupProgressPct == 0 && downloadingTasks.isNotEmpty,
    };
  }

  Future<void> _stopServiceSafely() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {
      // 忽略异常
    }
  }

  /// 释放监听并安全退出后台保活。
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _throttleTimer?.cancel();
    _throttleTimer = null;
    await _subscription?.cancel();
    _subscription = null;
    if (_isSupported) {
      _channel.setMethodCallHandler(null);
      if (_serviceActive) {
        _serviceActive = false;
        await _stopServiceSafely();
      }
    }
  }
}
