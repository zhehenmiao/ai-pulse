package com.example.ai_pulse.notif

import android.annotation.SuppressLint
import android.os.Build

enum class RomFamily(val key: String) {
    COLOR_OS("color_os"),
    HYPER_OS("hyper_os"),
    ORIGIN_OS("origin_os"),
    MAGIC_OS("magic_os"),
    HARMONY_EMUI("harmony_emui"),
    ONE_UI("one_ui"),
    AOSP_OTHER("aosp_other"),
}

data class DeviceRomProfile(
    val manufacturer: String,
    val brand: String,
    val sdkInt: Int,
    val romFamily: RomFamily,
    val romDisplayName: String,
    val liveFeatureName: String,
    val supportsNativeLiveUpdates: Boolean,
    val supportsColorSmallIconInCapsule: Boolean,
)

/**
 * Multi-OEM Android ROM detector supporting ColorOS, HyperOS/MIUI, OriginOS,
 * MagicOS, HarmonyOS/EMUI, Samsung One UI, and stock/AOSP Android.
 */
object DeviceRomDetector {
    @Volatile
    private var cached: DeviceRomProfile? = null

    fun detect(): DeviceRomProfile {
        cached?.let { return it }
        val profile = detectInternal()
        cached = profile
        return profile
    }

    private fun detectInternal(): DeviceRomProfile {
        val mfr = (Build.MANUFACTURER ?: "").trim()
        val brand = (Build.BRAND ?: "").trim()
        val lower = "${mfr.lowercase()} ${brand.lowercase()}"
        val sdk = Build.VERSION.SDK_INT

        val oplusVer = getSysProp("ro.build.version.oplusrom").ifEmpty {
            getSysProp("ro.build.version.opporom")
        }
        val hyperVer = getSysProp("ro.mi.os.version.name")
        val miuiVer = getSysProp("ro.miui.ui.version.name")
        val vivoVer = getSysProp("ro.vivo.os.version").ifEmpty {
            getSysProp("ro.vivo.os.build.display.id")
        }
        val magicVer = getSysProp("ro.build.version.magic")
        val emuiVer = getSysProp("ro.build.version.emui")
        val harmonyVer = getSysProp("hw_sc.build.platform.version")
        val oneUiVer = getSysProp("ro.build.version.oneui")

        val romFamily: RomFamily
        val romDisplay: String
        val liveName: String

        when {
            oplusVer.isNotEmpty() || lower.contains("oneplus") || lower.contains("oppo") || lower.contains("realme") -> {
                romFamily = RomFamily.COLOR_OS
                val shortVer = extractMajor(oplusVer)
                romDisplay = if (shortVer.isNotEmpty()) "ColorOS $shortVer" else "ColorOS"
                liveName = "流体云"
            }
            hyperVer.isNotEmpty() || miuiVer.isNotEmpty() || lower.contains("xiaomi") || lower.contains("redmi") || lower.contains("poco") -> {
                romFamily = RomFamily.HYPER_OS
                val shortVer = extractMajor(hyperVer.ifEmpty { miuiVer })
                romDisplay = if (hyperVer.isNotEmpty()) {
                    if (shortVer.isNotEmpty()) "HyperOS $shortVer" else "HyperOS"
                } else {
                    if (shortVer.isNotEmpty()) "MIUI $shortVer" else "HyperOS"
                }
                liveName = "焦点通知"
            }
            vivoVer.isNotEmpty() || lower.contains("vivo") || lower.contains("iqoo") -> {
                romFamily = RomFamily.ORIGIN_OS
                val shortVer = extractMajor(vivoVer)
                romDisplay = if (shortVer.isNotEmpty()) "OriginOS $shortVer" else "OriginOS"
                liveName = "原子岛"
            }
            magicVer.isNotEmpty() || lower.contains("honor") -> {
                romFamily = RomFamily.MAGIC_OS
                val shortVer = extractMajor(magicVer)
                romDisplay = if (shortVer.isNotEmpty()) "MagicOS $shortVer" else "MagicOS"
                liveName = "灵动胶囊"
            }
            harmonyVer.isNotEmpty() || emuiVer.isNotEmpty() || lower.contains("huawei") -> {
                romFamily = RomFamily.HARMONY_EMUI
                val shortVer = extractMajor(harmonyVer.ifEmpty { emuiVer })
                romDisplay = if (harmonyVer.isNotEmpty()) {
                    if (shortVer.isNotEmpty()) "HarmonyOS $shortVer" else "HarmonyOS"
                } else {
                    if (shortVer.isNotEmpty()) "EMUI $shortVer" else "EMUI"
                }
                liveName = "实况窗"
            }
            oneUiVer.isNotEmpty() || lower.contains("samsung") -> {
                romFamily = RomFamily.ONE_UI
                val major = parseOneUiMajor(oneUiVer)
                romDisplay = if (major.isNotEmpty()) "One UI $major" else "One UI"
                liveName = if (sdk >= 35) "Now Bar" else "实况进度卡"
            }
            else -> {
                romFamily = RomFamily.AOSP_OTHER
                romDisplay = "Android ${Build.VERSION.RELEASE ?: sdk}"
                liveName = if (sdk >= 36) "实时更新胶囊" else "夏莱进度卡"
            }
        }

        val nativeLive = sdk >= 36
        // Verified on ColorOS 16/17 (API 36+): full-color launcher icon renders cleanly in punch-hole capsule.
        // On Pixel/Samsung/Xiaomi/legacy Android, color mipmap smallIcons turn into solid white squares,
        // so we strictly use the monochrome vector R.drawable.ic_schale_status + colored largeIcon.
        val allowColorSmallIcon = (romFamily == RomFamily.COLOR_OS) && (sdk >= 36)

        return DeviceRomProfile(
            manufacturer = mfr.ifEmpty { "Android" },
            brand = brand.ifEmpty { mfr.ifEmpty { "Android" } },
            sdkInt = sdk,
            romFamily = romFamily,
            romDisplayName = romDisplay,
            liveFeatureName = liveName,
            supportsNativeLiveUpdates = nativeLive,
            supportsColorSmallIconInCapsule = allowColorSmallIcon,
        )
    }

    private fun extractMajor(raw: String): String {
        val m = Regex("(\\d+(?:\\.\\d+)?)").find(raw) ?: return ""
        return m.groupValues[1]
    }

    private fun parseOneUiMajor(raw: String): String {
        val num = raw.trim().toIntOrNull() ?: return ""
        if (num < 10000) return ""
        val major = num / 10000
        val minor = (num % 10000) / 100
        return if (minor > 0) "$major.$minor" else "$major"
    }

    @SuppressLint("PrivateApi")
    private fun getSysProp(key: String): String {
        return try {
            val cls = Class.forName("android.os.SystemProperties")
            val method = cls.getMethod("get", String::class.java, String::class.java)
            (method.invoke(null, key, "") as? String)?.trim() ?: ""
        } catch (_: Throwable) {
            ""
        }
    }
}
