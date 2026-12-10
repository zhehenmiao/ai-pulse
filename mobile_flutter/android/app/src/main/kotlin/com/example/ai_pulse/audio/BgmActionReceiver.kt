package com.example.ai_pulse.audio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles lock-screen / notification shade media action taps for SchaleBgmEngine.
 */
class BgmActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        SchaleBgmEngine.peekInstance()?.handleNotificationAction(action)
    }
}
