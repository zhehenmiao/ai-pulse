package com.example.ai_pulse.notif

import android.app.Notification
import android.app.PendingIntent
import android.content.Context

interface LiveNotificationAdapter {
    val engineId: String
    val engineLabel: String

    fun canHandle(profile: DeviceRomProfile, payload: LiveStudyPayload): Boolean

    fun buildNotification(
        context: Context,
        channelId: String,
        profile: DeviceRomProfile,
        payload: LiveStudyPayload,
        contentPi: PendingIntent,
        stopPi: PendingIntent,
    ): Notification
}
