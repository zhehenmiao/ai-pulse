package com.example.ai_pulse

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.example.ai_pulse.notif.DeviceRomDetector
import com.example.ai_pulse.notif.LiveNotificationRouter
import com.example.ai_pulse.notif.LiveStudyPayload
import com.example.ai_pulse.notif.OemSettingsNavigator
import com.example.ai_pulse.notif.ReminderScheduler

/**
 * Backwards-compatible Facade delegating to the unified multi-OEM notification architecture
 * under `com.example.ai_pulse.notif`.
 */
object FluidCloudManager {
    const val CHANNEL_FLUID_CLOUD = LiveNotificationRouter.CHANNEL_LIVE_CAPSULE
    const val CHANNEL_REMINDERS = LiveNotificationRouter.CHANNEL_REMINDERS
    const val CHANNEL_RAID_ALERT = LiveNotificationRouter.CHANNEL_RAID_ALERT

    const val NOTIF_ID_FLUID_CLOUD = 41001
    const val NOTIF_ID_TEST = 41002
    const val NOTIF_ID_EVENING = 41010
    const val NOTIF_ID_NOON = 41011

    const val ACTION_STOP_CAPSULE = "com.example.ai_pulse.ACTION_STOP_FLUID_CLOUD"
    const val ACTION_DAILY_REMINDER = "com.example.ai_pulse.ACTION_DAILY_REMINDER"

    val isCapsuleActive: Boolean
        get() = LiveNotificationRouter.isCapsuleActive

    fun ensureChannels(context: Context) = LiveNotificationRouter.ensureChannels(context)

    fun getStatus(
        context: Context,
        preferredStyle: String = "auto",
        hyperOsFocusEnabled: Boolean = true,
    ): Map<String, Any> = LiveNotificationRouter
        .getStatus(context, preferredStyle, hyperOsFocusEnabled)
        .toMap()

    fun openNotificationSettings(context: Context) =
        OemSettingsNavigator.openNotificationSettings(context)

    fun openPromotedSettings(context: Context) =
        OemSettingsNavigator.openLiveUpdateSettings(context, DeviceRomDetector.detect())

    fun openExactAlarmSettings(context: Context) =
        OemSettingsNavigator.openExactAlarmSettings(context)

    fun openBatteryOptimizationSettings(context: Context) =
        OemSettingsNavigator.openBatteryOptimizationSettings(context, DeviceRomDetector.detect())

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
        mode: String = "duty",
        preferredStyle: String = "auto",
        hyperOsFocusEnabled: Boolean = true,
    ): Boolean = LiveNotificationRouter.showOrUpdateLive(
        context,
        LiveStudyPayload(
            title = title,
            body = body,
            shortChip = shortChip,
            subText = subText,
            progress = progress,
            maxProgress = maxProgress,
            accentHex = accentHex,
            mode = mode,
            countdownEndMillis = countdownEndMillis,
            preferredStyle = preferredStyle,
            hyperOsFocusEnabled = hyperOsFocusEnabled,
        ),
    )

    fun cancelFluidCloud(context: Context) = LiveNotificationRouter.cancelLive(context)

    fun sendInstantNotification(
        context: Context,
        title: String,
        body: String,
        notifId: Int = NOTIF_ID_TEST,
    ): Boolean = LiveNotificationRouter.sendInstantNotification(context, title, body, notifId)

    fun scheduleDailyReminder(
        context: Context,
        slot: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
    ) = ReminderScheduler.scheduleDailyReminder(context, slot, hour, minute, title, body)

    fun cancelDailyReminder(context: Context, slot: String) =
        ReminderScheduler.cancelDailyReminder(context, slot)

    fun rescheduleAllSavedReminders(context: Context) =
        ReminderScheduler.rescheduleAllSavedReminders(context)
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
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            -> {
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
