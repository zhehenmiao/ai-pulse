package com.example.ai_pulse.notif

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.os.Build
import android.os.Bundle
import org.json.JSONObject

/**
 * Xiaomi / Redmi HyperOS Focus Notification Adapter.
 * Wraps the best base adapter (Android 16 Live Updates on API 36+, or Universal Schale Card on API 26–35)
 * and safely injects standard `miui.focus.param` JSON extras. Devices without OEM whitelist approval
 * gracefully ignore the extra and display the base Schale 4-color card with zero crash risk.
 */
class HyperOsFocusAdapter(
    private val android16Adapter: Android16LiveUpdateAdapter,
    private val universalAdapter: UniversalSchaleCardAdapter,
) : LiveNotificationAdapter {

    override val engineId: String = "hyperos_focus"
    override val engineLabel: String = "HyperOS 焦点通知"

    override fun canHandle(profile: DeviceRomProfile, payload: LiveStudyPayload): Boolean {
        if (profile.romFamily != RomFamily.HYPER_OS) return false
        if (!payload.hyperOsFocusEnabled) return false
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
        val base = if (Build.VERSION.SDK_INT >= 36 && android16Adapter.canHandle(profile, payload)) {
            android16Adapter.buildNotification(context, channelId, profile, payload, contentPi, stopPi)
        } else {
            universalAdapter.buildNotification(context, channelId, profile, payload, contentPi, stopPi)
        }

        try {
            val accentStr = String.format("#%06X", 0xFFFFFF and payload.accentHex)
            val focusJson = JSONObject().apply {
                put("protocol", 1)
                put("enableFloat", false)
                put("ticker", payload.safeChip)
                put("updatable", true)
                put(
                    "param_v2",
                    JSONObject().apply {
                        put("business", "schale_study")
                        put("ticker", payload.safeChip)
                        put(
                            "baseInfo",
                            JSONObject().apply {
                                put("title", payload.title)
                                put("content", payload.body)
                                put("subTitle", payload.subText)
                                put("colorTitle", accentStr)
                            },
                        )
                        put(
                            "progressInfo",
                            JSONObject().apply {
                                put("progress", payload.progressPercent)
                                put("colorProgress", accentStr)
                            },
                        )
                    },
                )
            }
            val extras = base.extras ?: Bundle()
            extras.putString("miui.focus.param", focusJson.toString())
            base.extras = extras
        } catch (_: Throwable) {
            // Gracefully fall back to base notification if JSON/extras fail
        }

        return base
    }
}
