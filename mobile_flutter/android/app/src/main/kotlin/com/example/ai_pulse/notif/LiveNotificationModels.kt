package com.example.ai_pulse.notif

data class LiveStudyPayload(
    val title: String,
    val body: String,
    val shortChip: String,
    val subText: String,
    val progress: Int,
    val maxProgress: Int,
    val accentHex: Int,
    val mode: String = "duty", // "duty" | "raid" | "focus"
    val countdownEndMillis: Long? = null,
    val preferredStyle: String = "auto", // "auto" | "native" | "schale_card"
    val hyperOsFocusEnabled: Boolean = true,
) {
    val safeMax: Int get() = maxProgress.coerceAtLeast(1)
    val safeProgress: Int get() = progress.coerceIn(0, safeMax)
    val safeChip: String get() = shortChip.trim().take(7).ifEmpty { "夏莱执勤" }
    val progressPercent: Int get() = ((safeProgress * 100.0) / safeMax).toInt().coerceIn(0, 100)
    val isRaid: Boolean get() = mode == "raid" || accentHex == android.graphics.Color.parseColor("#FF3B6B")
}

data class DeviceLiveStatus(
    val notificationsEnabled: Boolean,
    val canPostPromoted: Boolean,
    val canScheduleExactAlarm: Boolean,
    val ignoringBatteryOptimizations: Boolean,
    val sdkInt: Int,
    val manufacturer: String,
    val romFamily: String,
    val romDisplayName: String,
    val liveFeatureName: String,
    val activeEngineId: String,
    val activeEngineLabel: String,
    val isCapsuleActive: Boolean,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "notificationsEnabled" to notificationsEnabled,
        "canPostPromoted" to canPostPromoted,
        "canScheduleExactAlarm" to canScheduleExactAlarm,
        "ignoringBatteryOptimizations" to ignoringBatteryOptimizations,
        "sdkInt" to sdkInt,
        "manufacturer" to manufacturer,
        "romFamily" to romFamily,
        "romDisplayName" to romDisplayName,
        "liveFeatureName" to liveFeatureName,
        "activeEngineId" to activeEngineId,
        "activeEngineLabel" to activeEngineLabel,
        "isCapsuleActive" to isCapsuleActive,
    )
}
