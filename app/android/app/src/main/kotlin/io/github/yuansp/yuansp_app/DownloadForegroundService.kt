package io.github.yuansp.yuansp_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

/**
 * 猿视频 Android 离线缓存前台服务：
 * 在用户退到后台或锁屏后维持网络连接与局部唤醒锁，确保整部剧集在后台持续完成缓存，
 * 并在通知栏实时展示下载进度与「暂停全部」快捷操作。
 */
class DownloadForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "yuansp_download_channel"
        const val NOTIFICATION_ID = 4201
        const val ACTION_UPDATE = "io.github.yuansp.action.DOWNLOAD_UPDATE"
        const val ACTION_STOP = "io.github.yuansp.action.DOWNLOAD_STOP"
        const val ACTION_PAUSE_ALL = "io.github.yuansp.action.DOWNLOAD_PAUSE_ALL"

        const val EXTRA_TITLE = "title"
        const val EXTRA_CONTENT = "content"
        const val EXTRA_PROGRESS = "progress"
        const val EXTRA_INDETERMINATE = "indeterminate"

        private const val WAKE_LOCK_TAG = "yuansp:DownloadWakeLock"
        private const val WAKE_LOCK_TIMEOUT_MS = 3L * 60L * 60L * 1000L

        /** 用户点击通知栏「暂停全部」或系统 dataSync 配额超时时通知 Flutter 层暂停队列。 */
        @Volatile
        var onPauseAllRequested: (() -> Unit)? = null
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                releaseWakeLock()
                stopForegroundCompat()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_PAUSE_ALL -> {
                mainHandler.post { onPauseAllRequested?.invoke() }
                releaseWakeLock()
                stopForegroundCompat()
                stopSelf()
                return START_NOT_STICKY
            }
        }

        val title = intent?.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
            ?: "猿视频 · 离线缓存中"
        val content = intent?.getStringExtra(EXTRA_CONTENT)?.takeIf { it.isNotBlank() }
            ?: "正在后台保持下载..."
        val progress = (intent?.getIntExtra(EXTRA_PROGRESS, 0) ?: 0).coerceIn(0, 100)
        val indeterminate = intent?.getBooleanExtra(EXTRA_INDETERMINATE, false) ?: false

        acquireWakeLock()
        val notification = buildNotification(title, content, progress, indeterminate)
        val fgType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
        } else {
            0
        }
        try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, fgType)
        } catch (_: Throwable) {
            // 忽略特定系统策略下重复提升前台服务状态时的异常
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        // Android 15+ 若 dataSync 配额触及系统上限，优雅暂停全部任务并停服防止 ForegroundServiceDidNotStopInTimeException
        mainHandler.post { onPauseAllRequested?.invoke() }
        releaseWakeLock()
        stopForegroundCompat()
        stopSelf(startId)
    }

    override fun onDestroy() {
        releaseWakeLock()
        stopForegroundCompat()
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "离线视频缓存",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "显示剧集离线缓存实时进度与后台下载保活状态"
            setShowBadge(false)
            enableVibration(false)
            setSound(null, null)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(
        title: String,
        content: String,
        progress: Int,
        indeterminate: Boolean,
    ): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val pauseIntent = Intent(this, DownloadForegroundService::class.java).apply {
            action = ACTION_PAUSE_ALL
        }
        val pausePi = PendingIntent.getService(
            this,
            1,
            pauseIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(content)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setProgress(100, progress, indeterminate)
            .setContentIntent(contentPi)
            .addAction(
                android.R.drawable.ic_media_pause,
                "暂停全部",
                pausePi,
            )
            .build()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                wakeLock = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)?.apply {
                    setReferenceCounted(false)
                }
            }
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire(WAKE_LOCK_TIMEOUT_MS)
            }
        } catch (_: Throwable) {
            // 忽略无唤醒锁权限或厂商限制异常
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Throwable) {
            // 忽略重复释放异常
        }
    }

    private fun stopForegroundCompat() {
        try {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        } catch (_: Throwable) {
            // 忽略已停止异常
        }
    }
}
