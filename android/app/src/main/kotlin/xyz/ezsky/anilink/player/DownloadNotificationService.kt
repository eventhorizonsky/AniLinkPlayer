package xyz.ezsky.anilink.player

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * 离线缓存前台服务：只负责挂一条常驻进度通知，让系统把 App 进程视为
 * 「用户可见的前台任务」，退到后台后不被冻结 / 回收。
 *
 * 真正的下载仍在 Dart 侧（[xyz.ezsky.anilink.player.MainActivity] 的同一进程里）
 * 进行；这里不持有任何队列，进程被杀时通知随之消失（START_NOT_STICKY），
 * 不会留下一条永远停在 0% 的假进度。
 */
class DownloadNotificationService : Service() {
    companion object {
        private const val CHANNEL_ID = "anilink_downloads"
        private const val NOTIFICATION_ID = 4201
        private const val ACTION_UPDATE = "xyz.ezsky.anilink.player.action.UPDATE_DOWNLOAD"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"
        private const val EXTRA_PROGRESS = "progress"
        private const val EXTRA_MAX = "max"

        @Volatile
        private var running = false

        /** 首次启动（App 在前台时由 Dart 调用）。 */
        fun start(
            context: Context,
            title: String,
            text: String,
            progress: Int,
            max: Int,
        ): Boolean {
            return try {
                val intent = buildIntent(context, title, text, progress, max)
                val alreadyRunning = running
                running = true
                if (alreadyRunning) {
                    context.startService(intent)
                } else {
                    ContextCompat.startForegroundService(context, intent)
                }
                true
            } catch (_: Throwable) {
                running = false
                // Android 12+ 在后台禁止启动前台服务等场景：失败就退回普通下载，
                // 不影响下载逻辑本身。
                false
            }
        }

        /** 更新已启动的前台通知；未启动时退回 [start]。 */
        fun update(
            context: Context,
            title: String,
            text: String,
            progress: Int,
            max: Int,
        ): Boolean = start(context, title, text, progress, max)

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, DownloadNotificationService::class.java))
            } catch (_: Throwable) {
                // 忽略。
            }
        }

        private fun buildIntent(
            context: Context,
            title: String,
            text: String,
            progress: Int,
            max: Int,
        ): Intent {
            return Intent(context, DownloadNotificationService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_TEXT, text)
                putExtra(EXTRA_PROGRESS, progress)
                putExtra(EXTRA_MAX, max)
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = true
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "AniLink 正在缓存"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: ""
        val progress = intent?.getIntExtra(EXTRA_PROGRESS, 0) ?: 0
        val max = intent?.getIntExtra(EXTRA_MAX, 0) ?: 0
        val notification = buildNotification(title, text, progress, max)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            START_NOT_STICKY
        } catch (_: Throwable) {
            running = false
            try {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } catch (_: Throwable) {
                // 忽略。
            }
            stopSelf()
            START_NOT_STICKY
        }
    }

    private fun buildNotification(
        title: String,
        text: String,
        progress: Int,
        max: Int,
    ): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(this, 0, launchIntent, pendingFlags)

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setContentIntent(contentIntent)
        if (max > 0) {
            builder.setProgress(max, progress.coerceIn(0, max), false)
        } else {
            builder.setProgress(0, 0, true)
        }
        return builder.build()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "离线缓存",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "显示正在进行的离线缓存任务"
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    override fun onDestroy() {
        running = false
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Throwable) {
            // 忽略。
        }
        super.onDestroy()
    }
}
