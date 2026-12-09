package com.example.ai_pulse.notif

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import com.example.ai_pulse.R

/**
 * Official Android 16+ (API 36) Live Updates Adapter using Notification.ProgressStyle,
 * 4-tier Schale milestone segments, custom tracker icon, shortCriticalText, and
 * android.requestPromotedOngoing.
 *
 * - On ColorOS 16/17 (OnePlus/OPPO/Realme): preserves full-color R.mipmap.ic_launcher in punch-hole capsule.
 * - On Pixel / Samsung One UI 8+ / Xiaomi Android 16+: uses monochrome vector R.drawable.ic_schale_status
 *   as smallIcon + full-color largeIcon to prevent white-square status bar icons.
 */
class Android16LiveUpdateAdapter : LiveNotificationAdapter {
    override val engineId: String = "android16_live_updates"
    override val engineLabel: String = "Android 16 原生实况"

    override fun canHandle(profile: DeviceRomProfile, payload: LiveStudyPayload): Boolean {
        if (Build.VERSION.SDK_INT < 36) return false
        return payload.preferredStyle != "schale_card"
    }

    override fun buildNotification(
        context: Context,
        channelId: String,
        profile: DeviceRomProfile,
        payload: LiveStudyPayload,
        contentPi: PendingIntent,
        stopPi: PendingIntent,
    ): Notification {
        val builder = Notification.Builder(context, channelId)
        val smallIconRes = if (profile.supportsColorSmallIconInCapsule) {
            R.mipmap.ic_launcher
        } else {
            R.drawable.ic_schale_status
        }

        builder
            .setSmallIcon(smallIconRes)
            .setColor(payload.accentHex)
            .setContentTitle(payload.title)
            .setContentText(payload.body)
            .setSubText(payload.subText)
            .setContentIntent(contentPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(Notification.Action.Builder(null, "继续学习", contentPi).build())
            .addAction(Notification.Action.Builder(null, "结束胶囊", stopPi).build())

        if (!profile.supportsColorSmallIconInCapsule) {
            try {
                val bmp = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)
                if (bmp != null) builder.setLargeIcon(bmp)
            } catch (_: Throwable) {}
        }

        val endMs = payload.countdownEndMillis
        if (endMs != null && endMs > System.currentTimeMillis()) {
            builder
                .setWhen(endMs)
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        } else {
            builder.setShowWhen(true)
        }

        if (Build.VERSION.SDK_INT >= 36) {
            val safeMax = payload.safeMax
            val safeProg = payload.safeProgress
            val q = (safeMax / 4).coerceAtLeast(1)
            val rem = (safeMax - q * 3).coerceAtLeast(1)
            val segments = if (payload.isRaid) {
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
                    Icon.createWithResource(context, R.drawable.ic_schale_tracker),
                )

            builder.setStyle(progressStyle)
            builder.setShortCriticalText(payload.safeChip)
            builder.addExtras(
                Bundle().apply {
                    putBoolean("android.requestPromotedOngoing", true)
                },
            )
        }

        return builder.build()
    }
}
