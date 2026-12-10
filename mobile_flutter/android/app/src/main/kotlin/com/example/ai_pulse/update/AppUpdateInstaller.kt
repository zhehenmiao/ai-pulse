package com.example.ai_pulse.update

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest

/**
 * Native Android in-app updater helper:
 * - Reads real versionName & versionCode from PackageManager
 * - Provides private cache directory for APK downloads
 * - Computes SHA-256 integrity hash
 * - Launches FileProvider package installer (in-place lossless upgrade)
 */
object AppUpdateInstaller {

    fun getAppVersion(context: Context): Map<String, Any> {
        return try {
            val pm = context.packageManager
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(context.packageName, 0)
            }
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            mapOf(
                "versionName" to (info.versionName ?: "2.2.0"),
                "versionCode" to code,
                "packageName" to context.packageName,
            )
        } catch (_: Throwable) {
            mapOf(
                "versionName" to "2.2.0",
                "versionCode" to 3L,
                "packageName" to context.packageName,
            )
        }
    }

    fun getUpdateCacheDir(context: Context): String {
        val dir = File(context.cacheDir, "apk_updates").apply {
            if (!exists()) mkdirs()
        }
        return dir.absolutePath
    }

    fun canRequestPackageInstalls(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                context.packageManager.canRequestPackageInstalls()
            } catch (_: Throwable) {
                true
            }
        } else {
            true
        }
    }

    fun openInstallPermissionSettings(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                    data = Uri.parse("package:${context.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                true
            } catch (_: Throwable) {
                false
            }
        } else {
            true
        }
    }

    fun installApk(context: Context, apkPath: String): Map<String, Any?> {
        val file = File(apkPath)
        if (!file.exists() || file.length() < 1024L) {
            return mapOf("started" to false, "needsPermission" to false, "error" to "安装包文件不存在或已损坏")
        }
        if (!canRequestPackageInstalls(context)) {
            openInstallPermissionSettings(context)
            return mapOf(
                "started" to false,
                "needsPermission" to true,
                "error" to "请先开启「允许安装未知应用」权限后再次点击安装",
            )
        }
        return try {
            val uri: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                FileProvider.getUriForFile(
                    context,
                    "${context.packageName}.fileprovider",
                    file,
                )
            } else {
                Uri.fromFile(file)
            }
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(intent)
            mapOf("started" to true, "needsPermission" to false, "error" to null)
        } catch (e: Throwable) {
            mapOf("started" to false, "needsPermission" to false, "error" to (e.message ?: "无法拉起系统安装器"))
        }
    }

    fun computeFileSha256(path: String): String? {
        val file = File(path)
        if (!file.exists() || !file.isFile) return null
        return try {
            val digest = MessageDigest.getInstance("SHA-256")
            FileInputStream(file).use { input ->
                val buf = ByteArray(16384)
                while (true) {
                    val read = input.read(buf)
                    if (read <= 0) break
                    digest.update(buf, 0, read)
                }
            }
            digest.digest().joinToString("") { "%02X".format(it) }
        } catch (_: Throwable) {
            null
        }
    }

    fun openExternalUrl(context: Context, url: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }
}
