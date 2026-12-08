package com.example.ai_pulse

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import java.util.Calendar

/**
 * 一加 ColorOS 16/17 流体云（Android 16+ Live Updates）+ 离线每日学习提醒通知管理器
 * 严格遵循 Android 16+ Notification.ProgressStyle + POST_PROMOTED_NOTIFICATIONS 规范：
 * - 非 RemoteViews，非 colorized，设置 Ongoing + contentTitle + shortCriticalText + requestPromotedOngoing
 * - 在 ColorOS 17 上自动点亮挖孔状态栏流体云胶囊与锁屏实时大卡片
 */
object FluidCloudManager {
    const val CHANNEL_FLUID_CLOUD = "schale_fluid_cloud_v1"
    const val CHANNEL_REMINDERS = "schale_reminders_v1"

    const val NOTIF_ID_FLUID_CLOUD = 41001
    const val NOTIF_ID_TEST = 41002
    const val NOTIF_ID_EVENING = 41010
    const val NOTIF_ID_NOON = 41011

    const val ACTION_STOP_CAPSULE = "com.example.ai_pulse.ACTION_STOP_FLUID_CLOUD"
    const val ACTION_DAILY_REMINDER = "com.example.ai_pulse.ACTION_DAILY_REMINDER"

    private const val PREFS_NAME = "ai_pulse_reminders_v1"

    @Volatile
    var isCapsuleActive: Boolean = false
        private set

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java) ?: return

        val liveChannel = NotificationChannel(
            CHANNEL_FLUID_CLOUD,
            "夏莱流体云实时活动",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "在一加 ColorOS 流体云挖孔胶囊与锁屏展示总力战、今日执勤与专注学习实时进度"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        nm.createNotificationChannel(liveChannel)

        val reminderChannel = NotificationChannel(
            CHANNEL_REMINDERS,
            "夏莱学习提醒与 MomoTalk",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "每日夏莱执勤提醒、免费单抽提醒与 AI 备考通知"
            enableVibration(true)
            setShowBadge(true)
        }
        nm.createNotificationChannel(reminderChannel)
    }

    fun getStatus(context: Context): Map<String, Any> {
        ensureChannels(context)
        val nm = context.getSystemService(NotificationManager::class.java)
        val postGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        val enabled = postGranted && (nm?.areNotificationsEnabled() ?: true)
        val canPromote = if (Build.VERSION.SDK_INT >= 36) {
            try {
                nm?.canPostPromotedNotifications() ?: false
            } catch (_: Throwable) {
                false
            }
        } else {
            false
        }
        return mapOf(
            "notificationsEnabled" to enabled,
            "canPostPromoted" to canPromote,
            "sdkInt" to Build.VERSION.SDK_INT,
            "isCapsuleActive" to isCapsuleActive,
        )
    }

    fun openNotificationSettings(context: Context) {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun openPromotedSettings(context: Context) {
        try {
            if (Build.VERSION.SDK_INT >= 36) {
                val intent = Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                return
            }
        } catch (_: Throwable) {}
        openNotificationSettings(context)
    }

    /**
     * 点亮或更新一加 ColorOS 17 流体云胶囊 & 锁屏实时大卡片
     */
    fun showOrUpdateFluidCloud(
        context: Context,
        title: String,
        body: String,
        shortChip: String,
        subText: String,
        progress: Int,
        maxProgress: Int,
        accentHex: Int,
        countdownEndMillis: Long? = null,
    ): Boolean {
        ensureChannels(context)
        val nm = context.getSystemService(NotificationManager::class.java) ?: return false

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(
            context,
            101,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val stopIntent = Intent(context, FluidCloudActionReceiver::class.java).apply {
            action = ACTION_STOP_CAPSULE
        }
        val stopPi = PendingIntent.getBroadcast(
            context,
            102,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val safeMax = maxProgress.coerceAtLeast(1)
        val safeProg = progress.coerceIn(0, safeMax)
        val safeChip = shortChip.trim().take(7).ifEmpty { "夏莱执勤" }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_FLUID_CLOUD)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_schale_status)
            .setColor(accentHex)
            .setContentTitle(title)
            .setContentText(body)
            .setSubText(subText)
            .setContentIntent(contentPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(
                Notification.Action.Builder(null, "继续学习", contentPi).build()
            )
            .addAction(
                Notification.Action.Builder(null, "结束胶囊", stopPi).build()
            )

        if (countdownEndMillis != null && countdownEndMillis > System.currentTimeMillis()) {
            builder
                .setWhen(countdownEndMillis)
                .setShowWhen(true)
                .setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
        } else {
            builder.setShowWhen(true)
        }

        if (Build.VERSION.SDK_INT >= 36) {
            // Official Android 16/17 Live Updates API (natively rendered by ColorOS 16/17 流体云!)
            // Blue Archive multi-tier segmented bar + 4 milestone checkpoints + custom Schale Star tracker!
            val isRaid = accentHex == Color.parseColor("#FF3B6B")
            val q = (safeMax / 4).coerceAtLeast(1)
            val rem = (safeMax - q * 3).coerceAtLeast(1)
            val segments = if (isRaid) {
                listOf(
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#00C2FF")),
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#FFB82E")),
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#FF6FAE")),
                    Notification.ProgressStyle.Segment(rem).setColor(Color.parseColor("#FF3B6B")),
                )
            } else {
                listOf(
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#38BDF8")),
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#128AFA")),
                    Notification.ProgressStyle.Segment(q).setColor(Color.parseColor("#FF6FAE")),
                    Notification.ProgressStyle.Segment(rem).setColor(Color.parseColor("#FFD84D")),
                )
            }
            val points = listOf(
                Notification.ProgressStyle.Point(q).setColor(Color.parseColor("#38BDF8")),
                Notification.ProgressStyle.Point(q * 2).setColor(Color.parseColor("#128AFA")),
                Notification.ProgressStyle.Point(q * 3).setColor(Color.parseColor("#FF6FAE")),
            )

            val progressStyle = Notification.ProgressStyle()
                .setStyledByProgress(true)
                .setProgressSegments(segments)
                .setProgressPoints(points)
                .setProgress(safeProg)
                .setProgressTrackerIcon(
                    Icon.createWithResource(context, R.drawable.ic_schale_tracker)
                )

            builder.setStyle(progressStyle)
            builder.setShortCriticalText(safeChip)
            builder.addExtras(Bundle().apply {
                putBoolean("android.requestPromotedOngoing", true)
            })
        } else {
            builder.setProgress(safeMax, safeProg, false)
            val extras = Bundle().apply {
                putBoolean("android.requestPromotedOngoing", true)
            }
            builder.addExtras(extras)
        }

        val notif = builder.build()
        nm.notify(NOTIF_ID_FLUID_CLOUD, notif)
        isCapsuleActive = true
        return true
    }

    fun cancelFluidCloud(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm?.cancel(NOTIF_ID_FLUID_CLOUD)
        isCapsuleActive = false
    }

    /**
     * 发送一条立即展示的 MomoTalk / 夏莱通知（用于测试通道或即时反馈）
     */
    fun sendInstantNotification(
        context: Context,
        title: String,
        body: String,
        notifId: Int = NOTIF_ID_TEST,
    ): Boolean {
        ensureChannels(context)
        val nm = context.getSystemService(NotificationManager::class.java) ?: return false

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_REMINDERS)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val notif = builder
            .setSmallIcon(R.drawable.ic_schale_status)
            .setColor(Color.parseColor("#128AFA"))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(pi)
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()

        nm.notify(notifId, notif)
        return true
    }

    /**
     * 离线精准调度每日定时学习提醒（支持 evening / noon 两档，重启手机后自动恢复）
     */
    fun scheduleDailyReminder(
        context: Context,
        slot: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
    ) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("${slot}_enabled", true)
            .putInt("${slot}_hour", hour)
            .putInt("${slot}_minute", minute)
            .putString("${slot}_title", title)
            .putString("${slot}_body", body)
            .apply()

        scheduleAlarmInternal(context, slot, hour, minute, title, body)
    }

    fun cancelDailyReminder(context: Context, slot: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("${slot}_enabled", false).apply()

        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val pi = buildReminderPendingIntent(context, slot, "", "")
        am.cancel(pi)
    }

    fun rescheduleAllSavedReminders(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        for (slot in listOf("evening", "noon")) {
            if (prefs.getBoolean("${slot}_enabled", false)) {
                val h = prefs.getInt("${slot}_hour", if (slot == "evening") 20 else 12)
                val m = prefs.getInt("${slot}_minute", 30)
                val title = prefs.getString("${slot}_title", "SCHALE // 夏莱执勤提醒") ?: "SCHALE // 夏莱执勤提醒"
                val body = prefs.getString("${slot}_body", "老师，今天还有词条关卡与免费单抽等你完成哦！") ?: ""
                scheduleAlarmInternal(context, slot, h, m, title, body)
            }
        }
    }

    private fun scheduleAlarmInternal(
        context: Context,
        slot: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
    ) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
            set(Calendar.MINUTE, minute.coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis() + 5000L) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        val pi = buildReminderPendingIntent(context, slot, title, body)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
            }
        } catch (_: Throwable) {}
    }

    private fun buildReminderPendingIntent(
        context: Context,
        slot: String,
        title: String,
        body: String,
    ): PendingIntent {
        val reqCode = if (slot == "evening") NOTIF_ID_EVENING else NOTIF_ID_NOON
        val intent = Intent(context, StudyReminderReceiver::class.java).apply {
            action = ACTION_DAILY_REMINDER
            putExtra("slot", slot)
            putExtra("title", title)
            putExtra("body", body)
        }
        return PendingIntent.getBroadcast(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

class FluidCloudActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == FluidCloudManager.ACTION_STOP_CAPSULE) {
            FluidCloudManager.cancelFluidCloud(context)
        }
    }
}

class StudyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            Intent.ACTION_BOOT_COMPLETED -> {
                FluidCloudManager.rescheduleAllSavedReminders(context)
            }
            FluidCloudManager.ACTION_DAILY_REMINDER -> {
                val slot = intent.getStringExtra("slot") ?: "evening"
                val title = intent.getStringExtra("title") ?: "SCHALE // 夏莱执勤提醒"
                val body = intent.getStringExtra("body")
                    ?: "老师，今天的词条关卡、总力战和免费单抽在等你哦！"
                val notifId = if (slot == "evening") {
                    FluidCloudManager.NOTIF_ID_EVENING
                } else {
                    FluidCloudManager.NOTIF_ID_NOON
                }
                FluidCloudManager.sendInstantNotification(context, title, body, notifId)
                // Re-arm for tomorrow at the exact same time
                FluidCloudManager.rescheduleAllSavedReminders(context)
            }
        }
    }
}
