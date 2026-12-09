package com.example.ai_pulse.notif

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.os.Build
import android.os.PowerManager
import com.example.ai_pulse.FluidCloudActionReceiver
import com.example.ai_pulse.FluidCloudManager
import com.example.ai_pulse.MainActivity
import com.example.ai_pulse.R

/**
 * Strategy router orchestrating multi-OEM live capsule / progress card notifications
 * and standard Schale notifications with zero white-square icon glitches.
 */
object LiveNotificationRouter {
    const val CHANNEL_LIVE_CAPSULE = "schale_fluid_cloud_v1" // preserved for backwards compatibility
    const val CHANNEL_REMINDERS = "schale_reminders_v1"
    const val CHANNEL_RAID_ALERT = "schale_raid_alert_v1"

    private val android16Adapter = Android16LiveUpdateAdapter()
    private val universalAdapter = UniversalSchaleCardAdapter()
    private val hyperOsAdapter = HyperOsFocusAdapter(android16Adapter, universalAdapter)

    private val adapters: List<LiveNotificationAdapter> = listOf(
        hyperOsAdapter,
        android16Adapter,
        universalAdapter,
    )

    @Volatile
    var isCapsuleActive: Boolean = false
        private set

    @Volatile
    private var lastEngineId: String? = null

    @Volatile
    private var lastEngineLabel: String? = null

    @Volatile
    private var cachedLauncherBitmap: Bitmap? = null

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        val profile = DeviceRomDetector.detect()

        val liveChannel = NotificationChannel(
            CHANNEL_LIVE_CAPSULE,
            "夏莱${profile.liveFeatureName}实时进度",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "在状态栏实况胶囊与锁屏展示总力战、今日执勤与专注学习实时进度"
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

        val raidChannel = NotificationChannel(
            CHANNEL_RAID_ALERT,
            "总力战与连胜紧急提醒",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "总力战限时冲榜与连续学习保底提醒"
            enableVibration(true)
            setShowBadge(true)
        }
        nm.createNotificationChannel(raidChannel)
    }

    fun selectAdapter(
        profile: DeviceRomProfile,
        payload: LiveStudyPayload,
    ): LiveNotificationAdapter {
        return adapters.firstOrNull { it.canHandle(profile, payload) } ?: universalAdapter
    }

    fun getStatus(
        context: Context,
        preferredStyle: String = "auto",
        hyperOsFocusEnabled: Boolean = true,
    ): DeviceLiveStatus {
        ensureChannels(context)
        val profile = DeviceRomDetector.detect()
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
        val exactAlarm = ReminderScheduler.canScheduleExactAlarms(context)
        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val pm = context.getSystemService(PowerManager::class.java)
                pm?.isIgnoringBatteryOptimizations(context.packageName) ?: false
            } catch (_: Throwable) {
                false
            }
        } else {
            true
        }

        val probePayload = LiveStudyPayload(
            title = "",
            body = "",
            shortChip = "",
            subText = "",
            progress = 50,
            maxProgress = 100,
            accentHex = Color.parseColor("#128AFA"),
            preferredStyle = preferredStyle,
            hyperOsFocusEnabled = hyperOsFocusEnabled,
        )
        val resolved = selectAdapter(profile, probePayload)

        return DeviceLiveStatus(
            notificationsEnabled = enabled,
            canPostPromoted = canPromote,
            canScheduleExactAlarm = exactAlarm,
            ignoringBatteryOptimizations = ignoringBattery,
            sdkInt = profile.sdkInt,
            manufacturer = profile.manufacturer,
            romFamily = profile.romFamily.key,
            romDisplayName = profile.romDisplayName,
            liveFeatureName = profile.liveFeatureName,
            activeEngineId = lastEngineId ?: resolved.engineId,
            activeEngineLabel = lastEngineLabel ?: resolved.engineLabel,
            isCapsuleActive = isCapsuleActive,
        )
    }

    fun showOrUpdateLive(context: Context, payload: LiveStudyPayload): Boolean {
        ensureChannels(context)
        val nm = context.getSystemService(NotificationManager::class.java) ?: return false
        val profile = DeviceRomDetector.detect()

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
            action = FluidCloudManager.ACTION_STOP_CAPSULE
        }
        val stopPi = PendingIntent.getBroadcast(
            context,
            102,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val adapter = selectAdapter(profile, payload)
        val notification = try {
            adapter.buildNotification(
                context = context,
                channelId = CHANNEL_LIVE_CAPSULE,
                profile = profile,
                payload = payload,
                contentPi = contentPi,
                stopPi = stopPi,
            )
        } catch (_: Throwable) {
            universalAdapter.buildNotification(
                context = context,
                channelId = CHANNEL_LIVE_CAPSULE,
                profile = profile,
                payload = payload,
                contentPi = contentPi,
                stopPi = stopPi,
            )
        }

        nm.notify(FluidCloudManager.NOTIF_ID_FLUID_CLOUD, notification)
        isCapsuleActive = true
        lastEngineId = adapter.engineId
        lastEngineLabel = adapter.engineLabel
        return true
    }

    fun cancelLive(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm?.cancel(FluidCloudManager.NOTIF_ID_FLUID_CLOUD)
        isCapsuleActive = false
    }

    fun sendInstantNotification(
        context: Context,
        title: String,
        body: String,
        notifId: Int = FluidCloudManager.NOTIF_ID_TEST,
        channelId: String = CHANNEL_REMINDERS,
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
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        // Monochrome vector smallIcon prevents white-square bug across Pixel/Samsung/Xiaomi/Huawei/legacy Android;
        // full-color Schale Halo launcher icon displays cleanly as largeIcon in notification drawer!
        builder
            .setSmallIcon(R.drawable.ic_schale_status)
            .setColor(Color.parseColor("#128AFA"))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(pi)
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        getLauncherBitmap(context)?.let { builder.setLargeIcon(it) }

        nm.notify(notifId, builder.build())
        return true
    }

    private fun getLauncherBitmap(context: Context): Bitmap? {
        cachedLauncherBitmap?.let { return it }
        return try {
            val bmp = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)
            cachedLauncherBitmap = bmp
            bmp
        } catch (_: Throwable) {
            null
        }
    }
}
