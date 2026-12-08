package io.github.yuansp.yuansp_app

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.ThumbnailUtils
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * 猿视频 Android 主宿主窗口：注册设备媒体库与下载目录扫描通道。
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL_NAME = "io.github.yuansp/device_storage"
        private const val DOWNLOAD_CHANNEL_NAME = "io.github.yuansp/download_foreground"
        private const val REQ_VIDEO_PERMISSION = 4102
        private const val REQ_NOTIFICATION_PERMISSION = 4103
        private const val MAX_SOURCE_FILE_BYTES = 5L * 1024L * 1024L
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var downloadChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scanLocalVideos" -> handleScanLocalVideos(result)
                    "requestVideoPermission" -> handleRequestVideoPermission(result)
                    "extractVideoMeta" -> handleExtractVideoMeta(call.argument<List<String>>("paths"), result)
                    "scanDownloadSources" -> handleScanDownloadSources(result)
                    "openAllFilesAccessSettings" -> handleOpenAllFilesSettings(result)
                    else -> result.notImplemented()
                }
            }

        val dlChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DOWNLOAD_CHANNEL_NAME,
        )
        downloadChannel = dlChannel
        dlChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestNotificationPermission" -> handleRequestNotificationPermission(result)
                "startOrUpdate" -> handleStartOrUpdateDownloadService(
                    title = call.argument<String>("title"),
                    content = call.argument<String>("content"),
                    progress = call.argument<Int>("progress") ?: 0,
                    indeterminate = call.argument<Boolean>("indeterminate") ?: false,
                    result = result,
                )
                "stop" -> handleStopDownloadService(result)
                else -> result.notImplemented()
            }
        }

        DownloadForegroundService.onPauseAllRequested = {
            mainHandler.post {
                downloadChannel?.invokeMethod("pauseAll", null)
            }
        }
    }

    override fun onDestroy() {
        DownloadForegroundService.onPauseAllRequested = null
        super.onDestroy()
    }

    /**
     * 判断当前是否已获得读取本地视频权限。
     */
    private fun hasVideoReadPermission(): Boolean {
        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_VIDEO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        return ContextCompat.checkSelfPermission(this, perm) == PackageManager.PERMISSION_GRANTED
    }

    /**
     * 申请本地视频读取权限（Android 13+ 使用 READ_MEDIA_VIDEO）。
     */
    private fun handleRequestVideoPermission(result: MethodChannel.Result) {
        if (hasVideoReadPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.error("CANCELLED", "存在尚未完成的权限请求", null)
        pendingPermissionResult = result
        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_VIDEO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        ActivityCompat.requestPermissions(this, arrayOf(perm), REQ_VIDEO_PERMISSION)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_VIDEO_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        } else if (requestCode == REQ_NOTIFICATION_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        }
    }

    /**
     * Android 13+ 按需申请通知权限，用于展示后台缓存通知栏进度。
     */
    private fun handleRequestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingNotificationPermissionResult?.error("CANCELLED", "存在未完成的通知权限请求", null)
        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQ_NOTIFICATION_PERMISSION,
        )
    }

    /**
     * 启动或实时刷新前台下载保活服务通知。
     */
    private fun handleStartOrUpdateDownloadService(
        title: String?,
        content: String?,
        progress: Int,
        indeterminate: Boolean,
        result: MethodChannel.Result,
    ) {
        try {
            val intent = Intent(this, DownloadForegroundService::class.java).apply {
                action = DownloadForegroundService.ACTION_UPDATE
                putExtra(DownloadForegroundService.EXTRA_TITLE, title ?: "")
                putExtra(DownloadForegroundService.EXTRA_CONTENT, content ?: "")
                putExtra(DownloadForegroundService.EXTRA_PROGRESS, progress.coerceIn(0, 100))
                putExtra(DownloadForegroundService.EXTRA_INDETERMINATE, indeterminate)
            }
            ContextCompat.startForegroundService(this, intent)
            result.success(true)
        } catch (_: Throwable) {
            // 后台强行启动被系统限制时不崩溃，静默返回 false
            result.success(false)
        }
    }

    /**
     * 停止前台下载保活服务并移除常驻通知。
     */
    private fun handleStopDownloadService(result: MethodChannel.Result) {
        try {
            stopService(Intent(this, DownloadForegroundService::class.java))
            result.success(true)
        } catch (_: Throwable) {
            result.success(false)
        }
    }

    /**
     * 扫描系统 MediaStore 中的本地视频文件（按修改时间倒序返回）。
     */
    private fun handleScanLocalVideos(result: MethodChannel.Result) {
        if (!hasVideoReadPermission()) {
            result.success(
                mapOf(
                    "permissionDenied" to true,
                    "items" to emptyList<Map<String, Any?>>(),
                )
            )
            return
        }

        Thread {
            val items = ArrayList<Map<String, Any?>>()
            val projection = arrayOf(
                MediaStore.Video.Media._ID,
                MediaStore.Video.Media.DATA,
                MediaStore.Video.Media.DISPLAY_NAME,
                MediaStore.Video.Media.TITLE,
                MediaStore.Video.Media.BUCKET_DISPLAY_NAME,
                MediaStore.Video.Media.SIZE,
                MediaStore.Video.Media.DURATION,
                MediaStore.Video.Media.WIDTH,
                MediaStore.Video.Media.HEIGHT,
                MediaStore.Video.Media.DATE_MODIFIED,
            )

            try {
                contentResolver.query(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                    projection,
                    null,
                    null,
                    "${MediaStore.Video.Media.DATE_MODIFIED} DESC"
                )?.use { cursor ->
                    val idIdx = cursor.getColumnIndex(MediaStore.Video.Media._ID)
                    val dataIdx = cursor.getColumnIndex(MediaStore.Video.Media.DATA)
                    val nameIdx = cursor.getColumnIndex(MediaStore.Video.Media.DISPLAY_NAME)
                    val titleIdx = cursor.getColumnIndex(MediaStore.Video.Media.TITLE)
                    val bucketIdx = cursor.getColumnIndex(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
                    val sizeIdx = cursor.getColumnIndex(MediaStore.Video.Media.SIZE)
                    val durIdx = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                    val wIdx = cursor.getColumnIndex(MediaStore.Video.Media.WIDTH)
                    val hIdx = cursor.getColumnIndex(MediaStore.Video.Media.HEIGHT)
                    val modIdx = cursor.getColumnIndex(MediaStore.Video.Media.DATE_MODIFIED)

                    while (cursor.moveToNext()) {
                        val path = if (dataIdx >= 0) cursor.getString(dataIdx) ?: "" else ""
                        if (path.isBlank()) continue
                        val file = File(path)
                        if (!file.exists() || file.isHidden) continue

                        val id = if (idIdx >= 0) cursor.getLong(idIdx) else 0L
                        val displayName = if (nameIdx >= 0) cursor.getString(nameIdx) else null
                        val title = if (titleIdx >= 0) cursor.getString(titleIdx) else null
                        val folder = if (bucketIdx >= 0) cursor.getString(bucketIdx) else null
                        val sizeBytes = if (sizeIdx >= 0) cursor.getLong(sizeIdx) else file.length()
                        val durationMs = if (durIdx >= 0) cursor.getLong(durIdx) else 0L
                        val width = if (wIdx >= 0) cursor.getInt(wIdx) else 0
                        val height = if (hIdx >= 0) cursor.getInt(hIdx) else 0
                        val modifiedSec = if (modIdx >= 0) cursor.getLong(modIdx) else (file.lastModified() / 1000L)

                        val cleanTitle = displayName?.takeIf { it.isNotBlank() }
                            ?: title?.takeIf { it.isNotBlank() }
                            ?: file.name
                        val folderName = folder?.takeIf { it.isNotBlank() }
                            ?: file.parentFile?.name
                            ?: "本地视频"
                        val thumbPath = resolveVideoThumbnailPath(id, path, modifiedSec)

                        items.add(
                            mapOf(
                                "id" to id.toString(),
                                "path" to path,
                                "title" to cleanTitle,
                                "folderName" to folderName,
                                "sizeBytes" to sizeBytes,
                                "durationMs" to durationMs,
                                "width" to width,
                                "height" to height,
                                "modifiedMs" to (modifiedSec * 1000L),
                                "thumbnailPath" to thumbPath,
                            )
                        )
                    }
                }
                mainHandler.post {
                    result.success(
                        mapOf(
                            "permissionDenied" to false,
                            "items" to items,
                        )
                    )
                }
            } catch (e: Throwable) {
                mainHandler.post {
                    result.error("SCAN_VIDEOS_FAILED", e.message ?: "扫描本地视频失败", null)
                }
            }
        }.start()
    }

    /**
     * 为本地视频生成并缓存 JPEG 首帧缩略图（已存在缓存时直接复用）。
     */
    @Suppress("DEPRECATION")
    private fun resolveVideoThumbnailPath(
        mediaId: Long,
        videoPath: String,
        modifiedSec: Long,
    ): String? {
        return try {
            val thumbDir = File(cacheDir, "local_video_thumbs")
            if (!thumbDir.exists()) {
                thumbDir.mkdirs()
            }
            val outFile = File(thumbDir, "${mediaId}_${modifiedSec}.jpg")
            if (outFile.exists() && outFile.length() > 0L) {
                return outFile.absolutePath
            }

            val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val contentUri = ContentUris.withAppendedId(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                    mediaId,
                )
                contentResolver.loadThumbnail(contentUri, Size(480, 640), null)
            } else {
                ThumbnailUtils.createVideoThumbnail(
                    videoPath,
                    MediaStore.Images.Thumbnails.MINI_KIND,
                )
            }

            if (bitmap == null) {
                return null
            }

            try {
                FileOutputStream(outFile).use { fos ->
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 82, fos)
                    fos.flush()
                }
            } finally {
                bitmap.recycle()
            }

            if (outFile.exists() && outFile.length() > 0L) outFile.absolutePath else null
        } catch (_: Throwable) {
            null
        }
    }

    /**
     * 在后台线程批量提取手动添加本地视频的时长、分辨率与 JPEG 首帧缩略图。
     */
    private fun handleExtractVideoMeta(
        paths: List<String>?,
        result: MethodChannel.Result,
    ) {
        if (paths.isNullOrEmpty()) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }
        Thread {
            val out = ArrayList<Map<String, Any?>>()
            val thumbDir = File(cacheDir, "local_video_thumbs")
            if (!thumbDir.exists()) {
                thumbDir.mkdirs()
            }
            for (path in paths) {
                val file = File(path)
                if (!file.exists() || !file.isFile) continue
                var durationMs = 0L
                var width = 0
                var height = 0
                var thumbPath: String? = null
                val modifiedSec = file.lastModified() / 1000L
                val pathHash = path.hashCode().toUInt().toString(16)
                val outFile = File(thumbDir, "manual_${pathHash}_${modifiedSec}.jpg")
                if (outFile.exists() && outFile.length() > 0L) {
                    thumbPath = outFile.absolutePath
                }

                val retriever = MediaMetadataRetriever()
                try {
                    retriever.setDataSource(path)
                    durationMs = retriever.extractMetadata(
                        MediaMetadataRetriever.METADATA_KEY_DURATION
                    )?.toLongOrNull() ?: 0L
                    width = retriever.extractMetadata(
                        MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH
                    )?.toIntOrNull() ?: 0
                    height = retriever.extractMetadata(
                        MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT
                    )?.toIntOrNull() ?: 0

                    if (thumbPath == null) {
                        val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                            retriever.getScaledFrameAtTime(
                                -1L,
                                MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                                480,
                                640
                            )
                        } else {
                            retriever.getFrameAtTime(
                                -1L,
                                MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                            )
                        }
                        if (bitmap != null) {
                            try {
                                FileOutputStream(outFile).use { fos ->
                                    bitmap.compress(Bitmap.CompressFormat.JPEG, 82, fos)
                                    fos.flush()
                                }
                                if (outFile.exists() && outFile.length() > 0L) {
                                    thumbPath = outFile.absolutePath
                                }
                            } finally {
                                bitmap.recycle()
                            }
                        }
                    }
                } catch (_: Throwable) {
                    // 忽略个别损坏文件元数据读取异常
                } finally {
                    try {
                        retriever.release()
                    } catch (_: Throwable) {}
                }

                out.add(
                    mapOf(
                        "path" to path,
                        "durationMs" to durationMs,
                        "width" to width,
                        "height" to height,
                        "thumbnailPath" to thumbPath,
                    )
                )
            }
            mainHandler.post {
                result.success(out)
            }
        }.start()
    }

    /**
     * 仅扫描系统 Download 下载目录（含最多一层子目录）内的 .ysp.json / .json / .js 源配置文件。
     */
    private fun handleScanDownloadSources(result: MethodChannel.Result) {
        Thread {
            val hasAllFiles = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Environment.isExternalStorageManager()
            } else {
                hasVideoReadPermission()
            }
            val downloadDir = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            )
            val filesList = ArrayList<Map<String, Any?>>()

            fun collectFromDir(dir: File, depth: Int) {
                val children = dir.listFiles() ?: return
                for (child in children) {
                    if (child.isHidden || child.name.startsWith(".")) continue
                    if (child.isDirectory) {
                        if (depth < 1) {
                            collectFromDir(child, depth + 1)
                        }
                        continue
                    }
                    if (!child.isFile) continue
                    val lowerName = child.name.lowercase()
                    val isSupported = lowerName.endsWith(".ysp.json") ||
                        lowerName.endsWith(".json") ||
                        lowerName.endsWith(".js")
                    if (!isSupported) continue
                    val len = child.length()
                    if (len <= 0 || len > MAX_SOURCE_FILE_BYTES) continue

                    val kind = when {
                        lowerName.endsWith(".ysp.json") -> "ysp_json"
                        lowerName.endsWith(".json") -> "json"
                        else -> "js"
                    }
                    filesList.add(
                        mapOf(
                            "path" to child.absolutePath,
                            "name" to child.name,
                            "sizeBytes" to len,
                            "modifiedMs" to child.lastModified(),
                            "kind" to kind,
                        )
                    )
                }
            }

            try {
                if (downloadDir.exists() && downloadDir.isDirectory) {
                    collectFromDir(downloadDir, 0)
                }
                filesList.sortByDescending { (it["modifiedMs"] as? Number)?.toLong() ?: 0L }
                mainHandler.post {
                    result.success(
                        mapOf(
                            "directoryPath" to downloadDir.absolutePath,
                            "hasAllFilesAccess" to hasAllFiles,
                            "files" to filesList,
                        )
                    )
                }
            } catch (e: Throwable) {
                mainHandler.post {
                    result.error("SCAN_DOWNLOADS_FAILED", e.message ?: "扫描下载目录失败", null)
                }
            }
        }.start()
    }

    /**
     * 引导用户开启“所有文件访问权限”（Android 11+）或打开应用详情权限页。
     */
    private fun handleOpenAllFilesSettings(result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
            } else {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
            result.success(true)
        } catch (_: Throwable) {
            try {
                startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                result.success(true)
            } catch (e: Throwable) {
                result.error("OPEN_SETTINGS_FAILED", e.message ?: "无法打开权限设置页", null)
            }
        }
    }
}
