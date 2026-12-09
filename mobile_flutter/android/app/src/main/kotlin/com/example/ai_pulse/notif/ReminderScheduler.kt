package com.example.ai_pulse.notif

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.example.ai_pulse.FluidCloudManager
import com.example.ai_pulse.StudyReminderReceiver
import java.util.Calendar

/**
 * High-reliability offline daily reminder scheduler.
 * - Uses setExactAndAllowWhileIdle when SCHEDULE_EXACT_ALARM is granted (Android 12+)
 * - Gracefully degrades to setAndAllowWhileIdle when ungranted (zero SecurityException)
 * - Auto-reschedules across reboot, app update, time change, and timezone change
 */
object ReminderScheduler {
    private const val PREFS_NAME = "ai_pulse_reminders_v1"

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return try {
            val am = context.getSystemService(AlarmManager::class.java)
            am?.canScheduleExactAlarms() ?: false
        } catch (_: Throwable) {
            false
        }
    }

    fun scheduleDailyReminder(
        context: Context,
        slot: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
    ) {
        LiveNotificationRouter.ensureChannels(context)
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
                val title = prefs.getString("${slot}_title", "SCHALE // 夏莱执勤提醒")
                    ?: "SCHALE // 夏莱执勤提醒"
                val body = prefs.getString(
                    "${slot}_body",
                    "老师，今天还有词条关卡与免费单抽等你完成哦！",
                ) ?: ""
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
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
            }
        } catch (_: Throwable) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                }
            } catch (_: Throwable) {}
        }
    }

    private fun buildReminderPendingIntent(
        context: Context,
        slot: String,
        title: String,
        body: String,
    ): PendingIntent {
        val reqCode = if (slot == "evening") {
            FluidCloudManager.NOTIF_ID_EVENING
        } else {
            FluidCloudManager.NOTIF_ID_NOON
        }
        val intent = Intent(context, StudyReminderReceiver::class.java).apply {
            action = FluidCloudManager.ACTION_DAILY_REMINDER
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
