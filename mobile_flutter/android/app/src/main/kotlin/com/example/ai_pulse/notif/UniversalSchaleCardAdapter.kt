package com.example.ai_pulse.notif

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.os.Build
import android.widget.RemoteViews
import com.example.ai_pulse.R

/**
 * Universal fallback adapter for Android 8–15 (API 26–35) and user-selected custom mode.
 * Uses DecoratedCustomViewStyle + adaptive day/night RemoteViews with 4-segment Schale milestone bars
 * and monochrome vector smallIcon (R.drawable.ic_schale_status) to guarantee crisp visuals on every OEM.
 */
class UniversalSchaleCardAdapter : LiveNotificationAdapter {
    override val engineId: String = "universal_schale_card"
    override val engineLabel: String = "夏莱四色进度卡"

    override fun canHandle(profile: DeviceRomProfile, payload: LiveStudyPayload): Boolean = true

    override fun buildNotification(
        context: Context,
        channelId: String,
        profile: DeviceRomProfile,
        payload: LiveStudyPayload,
        contentPi: PendingIntent,
        stopPi: PendingIntent,
    ): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val pct = payload.progressPercent
        val seg1 = pct.coerceIn(0, 25)
        val seg2 = (pct - 25).coerceIn(0, 25)
        val seg3 = (pct - 50).coerceIn(0, 25)
        val seg4 = (pct - 75).coerceIn(0, 25)

        val compact = RemoteViews(context.packageName, R.layout.notif_schale_compact).apply {
            setTextViewText(R.id.schale_title, payload.title)
            setTextViewText(R.id.schale_chip, payload.safeChip)
            setProgressBar(R.id.schale_seg_1, 25, seg1, false)
            setProgressBar(R.id.schale_seg_2, 25, seg2, false)
            setProgressBar(R.id.schale_seg_3, 25, seg3, false)
            setProgressBar(R.id.schale_seg_4, 25, seg4, false)
        }

        val expanded = RemoteViews(context.packageName, R.layout.notif_schale_expanded).apply {
            setTextViewText(R.id.schale_title, payload.title)
            setTextViewText(R.id.schale_body, payload.body)
            setTextViewText(R.id.schale_chip, payload.safeChip)
            setTextViewText(R.id.schale_sub, payload.subText)
            setTextViewText(R.id.schale_percent, "$pct%")
            setProgressBar(R.id.schale_seg_1, 25, seg1, false)
            setProgressBar(R.id.schale_seg_2, 25, seg2, false)
            setProgressBar(R.id.schale_seg_3, 25, seg3, false)
            setProgressBar(R.id.schale_seg_4, 25, seg4, false)
        }

        builder
            .setSmallIcon(R.drawable.ic_schale_status)
            .setColor(payload.accentHex)
            .setContentTitle(payload.title)
            .setContentText(payload.body)
            .setSubText(payload.subText)
            .setContentIntent(contentPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setShowWhen(true)
            .addAction(Notification.Action.Builder(null, "继续学习", contentPi).build())
            .addAction(Notification.Action.Builder(null, "结束", stopPi).build())

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(compact)
                .setCustomBigContentView(expanded)
        } else {
            builder.setProgress(payload.safeMax, payload.safeProgress, false)
        }

        val endMs = payload.countdownEndMillis
        if (endMs != null && endMs > System.currentTimeMillis()) {
            builder.setWhen(endMs).setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
        }

        return builder.build()
    }
}
