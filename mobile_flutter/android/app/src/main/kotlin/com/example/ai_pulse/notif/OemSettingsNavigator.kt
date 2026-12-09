package com.example.ai_pulse.notif

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings

/**
 * Safe multi-OEM settings deep-link router with automatic fallback to standard
 * Android notification / app-details settings so no device ever crashes.
 */
object OemSettingsNavigator {

    fun openNotificationSettings(context: Context) {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (!tryStart(context, intent)) {
            openAppDetails(context)
        }
    }

    fun openLiveUpdateSettings(context: Context, profile: DeviceRomProfile) {
        if (Build.VERSION.SDK_INT >= 36) {
            val promo = Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(context, promo)) return
        }

        // OEM-specific fallback for pre-Android 16 devices
        val oemIntents = when (profile.romFamily) {
            RomFamily.HYPER_OS -> listOf(
                Intent("miui.intent.action.APP_PERM_EDITOR").apply {
                    putExtra("extra_pkgname", context.packageName)
                },
            )
            RomFamily.COLOR_OS -> listOf(
                Intent().setComponent(
                    ComponentName(
                        "com.oplus.notificationmanager",
                        "com.oplus.notificationmanager.AppNotificationSettingsActivity",
                    ),
                ).putExtra("pkg_name", context.packageName),
            )
            else -> emptyList()
        }

        for (candidate in oemIntents) {
            candidate.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (tryStart(context, candidate)) return
        }
        openNotificationSettings(context)
    }

    fun openExactAlarmSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(context, intent)) return
        }
        openAppDetails(context)
    }

    fun openBatteryOptimizationSettings(context: Context, profile: DeviceRomProfile) {
        // 1. Try OEM background/autostart power management pages first
        val oemTargets = when (profile.romFamily) {
            RomFamily.HYPER_OS -> listOf(
                ComponentName("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity"),
                ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            )
            RomFamily.COLOR_OS -> listOf(
                ComponentName("com.oplus.battery", "com.oplus.powermanager.fuelgaue.PowerUsageModelActivity"),
                ComponentName("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            )
            RomFamily.ORIGIN_OS -> listOf(
                ComponentName("com.iqoo.powersaving", "com.iqoo.powersaving.PowerSavingManagerActivity"),
                ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            )
            RomFamily.MAGIC_OS -> listOf(
                ComponentName("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            )
            RomFamily.HARMONY_EMUI -> listOf(
                ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            )
            else -> emptyList()
        }

        for (comp in oemTargets) {
            val i = Intent().setComponent(comp).apply {
                putExtra("package_name", context.packageName)
                putExtra("package_label", "蔚蓝智档")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(context, i)) return
        }

        // 2. Standard Android Battery Optimization list
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val ignoreList = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStart(context, ignoreList)) return
        }

        openAppDetails(context)
    }

    fun openAppDetails(context: Context) {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${context.packageName}")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        tryStart(context, intent)
    }

    private fun tryStart(context: Context, intent: Intent): Boolean {
        return try {
            val resolved = intent.resolveActivity(context.packageManager)
            if (resolved != null) {
                context.startActivity(intent)
                true
            } else {
                false
            }
        } catch (_: Throwable) {
            false
        }
    }
}
