package com.example.ai_pulse

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEVICE_CHANNEL = "ai_pulse/device"
        private const val REQ_PICK_IMAGE = 9042
        private const val REQ_PICK_AUDIO = 9043
        private const val REQ_POST_NOTIF = 9044
    }

    private var lockHighRefreshRate = true
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingImageSlot: String = "lobby"
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingAudioSlot: String = "click"
    private var pendingPermResult: MethodChannel.Result? = null
    private var deviceChannel: MethodChannel? = null
    private var mediaPlayer: MediaPlayer? = null
    private var systemTts: TextToSpeech? = null
    private var systemTtsReady = false
    private var soundEngine: BaSoundEngine? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL)
        deviceChannel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setHighRefreshRate" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        lockHighRefreshRate = enabled
                        applyRefreshRate()
                        result.success(true)
                    }
                    "vibrate" -> {
                        val durationMs = (call.argument<Int>("durationMs") ?: 14).toLong()
                        val amplitude = (call.argument<Int>("amplitude") ?: 128).coerceIn(1, 255)
                        val pattern = call.argument<String>("pattern") ?: "oneShot"
                        triggerVibration(durationMs, amplitude, pattern)
                        result.success(true)
                    }
                    "pickLocalImage" -> {
                        val slot = (call.argument<String>("slot") ?: "lobby")
                            .replace(Regex("[^a-zA-Z0-9_-]"), "")
                        pendingImageResult?.success(null)
                        pendingImageResult = result
                        pendingImageSlot = if (slot.isEmpty()) "lobby" else slot
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "image/*"
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_PICK_IMAGE)
                        } catch (e: Throwable) {
                            pendingImageResult = null
                            result.error("PICK_FAILED", e.message, null)
                        }
                    }
                    "playAudioBase64" -> {
                        val b64 = call.argument<String>("base64") ?: ""
                        val speed = (call.argument<Double>("speed") ?: 1.0).toFloat().coerceIn(0.5f, 2.0f)
                        playAudioBase64(b64, speed, result)
                    }
                    "speakSystemTts" -> {
                        val text = call.argument<String>("text") ?: ""
                        val speed = (call.argument<Double>("speed") ?: 1.0).toFloat().coerceIn(0.5f, 2.0f)
                        speakWithSystemTts(text, speed, result)
                    }
                    "stopAudio" -> {
                        stopAllAudio()
                        result.success(true)
                    }
                    "playSfx" -> {
                        val key = call.argument<String>("key") ?: "click"
                        soundEngine?.play(key)
                        result.success(true)
                    }
                    "setSfxConfig" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val volume = (call.argument<Double>("volume") ?: 0.75).toFloat()
                        soundEngine?.enabled = enabled
                        soundEngine?.volume = volume.coerceIn(0f, 1f)
                        result.success(true)
                    }
                    "pickCustomSfx" -> {
                        val slot = (call.argument<String>("slot") ?: "click")
                            .replace(Regex("[^a-zA-Z0-9_-]"), "")
                        pendingAudioResult?.success(null)
                        pendingAudioResult = result
                        pendingAudioSlot = if (slot.isEmpty()) "click" else slot
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "audio/*"
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_PICK_AUDIO)
                        } catch (e: Throwable) {
                            pendingAudioResult = null
                            result.error("PICK_AUDIO_FAILED", e.message, null)
                        }
                    }
                    "clearCustomSfx" -> {
                        val slot = call.argument<String>("slot")
                        if (slot.isNullOrBlank()) {
                            soundEngine?.clearAllCustomSlots()
                        } else {
                            soundEngine?.clearCustomSlot(slot)
                        }
                        result.success(true)
                    }
                    "getNotifStatus" -> {
                        val preferredStyle = call.argument<String>("preferredStyle") ?: "auto"
                        val hyperOsFocus = call.argument<Boolean>("hyperOsFocusEnabled") ?: true
                        result.success(
                            FluidCloudManager.getStatus(this, preferredStyle, hyperOsFocus)
                        )
                    }
                    "requestNotifPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            val granted = checkSelfPermission(
                                android.Manifest.permission.POST_NOTIFICATIONS
                            ) == PackageManager.PERMISSION_GRANTED
                            if (granted) {
                                result.success(FluidCloudManager.getStatus(this))
                            } else {
                                pendingPermResult?.success(FluidCloudManager.getStatus(this))
                                pendingPermResult = result
                                requestPermissions(
                                    arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                    REQ_POST_NOTIF
                                )
                            }
                        } else {
                            result.success(FluidCloudManager.getStatus(this))
                        }
                    }
                    "openNotifSettings" -> {
                        FluidCloudManager.openNotificationSettings(this)
                        result.success(true)
                    }
                    "openPromotedSettings" -> {
                        FluidCloudManager.openPromotedSettings(this)
                        result.success(true)
                    }
                    "openExactAlarmSettings" -> {
                        FluidCloudManager.openExactAlarmSettings(this)
                        result.success(true)
                    }
                    "openBatterySettings" -> {
                        FluidCloudManager.openBatteryOptimizationSettings(this)
                        result.success(true)
                    }
                    "startFluidCloud" -> {
                        val title = call.argument<String>("title") ?: "蔚蓝智档 · 夏莱执勤中"
                        val body = call.argument<String>("body") ?: "点击快速返回学习"
                        val shortChip = call.argument<String>("shortChip") ?: "夏莱执勤"
                        val subText = call.argument<String>("subText") ?: "SCHALE 蔚蓝智档"
                        val progress = call.argument<Int>("progress") ?: 50
                        val maxProgress = call.argument<Int>("maxProgress") ?: 100
                        val colorStr = call.argument<String>("accentHex") ?: "#128AFA"
                        val accentInt = try {
                            Color.parseColor(colorStr)
                        } catch (_: Throwable) {
                            Color.parseColor("#128AFA")
                        }
                        val countdownEnd = (call.argument<Number>("countdownEndMillis"))?.toLong()
                        val mode = call.argument<String>("mode") ?: "duty"
                        val preferredStyle = call.argument<String>("preferredStyle") ?: "auto"
                        val hyperOsFocus = call.argument<Boolean>("hyperOsFocusEnabled") ?: true
                        val ok = FluidCloudManager.showOrUpdateFluidCloud(
                            context = this,
                            title = title,
                            body = body,
                            shortChip = shortChip,
                            subText = subText,
                            progress = progress,
                            maxProgress = maxProgress,
                            accentHex = accentInt,
                            countdownEndMillis = countdownEnd,
                            mode = mode,
                            preferredStyle = preferredStyle,
                            hyperOsFocusEnabled = hyperOsFocus,
                        )
                        result.success(ok)
                    }
                    "stopFluidCloud" -> {
                        FluidCloudManager.cancelFluidCloud(this)
                        result.success(true)
                    }
                    "sendTestNotification" -> {
                        val title = call.argument<String>("title") ?: "MomoTalk · 夏莱助教"
                        val body = call.argument<String>("body") ?: "老师，通知通道测试成功！今天也要继续加油哦~"
                        val ok = FluidCloudManager.sendInstantNotification(this, title, body)
                        result.success(ok)
                    }
                    "scheduleReminder" -> {
                        val slot = call.argument<String>("slot") ?: "evening"
                        val hour = call.argument<Int>("hour") ?: 20
                        val minute = call.argument<Int>("minute") ?: 30
                        val title = call.argument<String>("title") ?: "SCHALE // 夏莱执勤提醒"
                        val body = call.argument<String>("body") ?: "老师，今天的词条关卡、总力战和免费单抽在等你哦！"
                        FluidCloudManager.scheduleDailyReminder(
                            this, slot, hour, minute, title, body
                        )
                        result.success(true)
                    }
                    "cancelReminder" -> {
                        val slot = call.argument<String>("slot") ?: "evening"
                        FluidCloudManager.cancelDailyReminder(this, slot)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_IMAGE) {
            val cb = pendingImageResult
            pendingImageResult = null
            if (cb == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                cb.success(null)
                return
            }
            try {
                val artDir = File(filesDir, "custom_art")
                if (!artDir.exists()) artDir.mkdirs()
                artDir.listFiles()?.forEach { f ->
                    if (f.name.startsWith("${pendingImageSlot}_")) {
                        f.delete()
                    }
                }
                val dest = File(artDir, "${pendingImageSlot}_${System.currentTimeMillis()}.img")
                contentResolver.openInputStream(uri)?.use { input ->
                    dest.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                cb.success(dest.absolutePath)
            } catch (e: Throwable) {
                cb.error("COPY_FAILED", e.message, null)
            }
        } else if (requestCode == REQ_PICK_AUDIO) {
            val cb = pendingAudioResult
            pendingAudioResult = null
            if (cb == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                cb.success(null)
                return
            }
            try {
                val sfxDir = File(filesDir, "custom_sfx")
                if (!sfxDir.exists()) sfxDir.mkdirs()
                sfxDir.listFiles()?.forEach { f ->
                    if (f.name.startsWith("${pendingAudioSlot}_")) {
                        f.delete()
                    }
                }
                val dest = File(sfxDir, "${pendingAudioSlot}_${System.currentTimeMillis()}.aud")
                contentResolver.openInputStream(uri)?.use { input ->
                    dest.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                soundEngine?.reloadSlot(pendingAudioSlot)
                cb.success(dest.absolutePath)
            } catch (e: Throwable) {
                cb.error("AUDIO_COPY_FAILED", e.message, null)
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIF) {
            val cb = pendingPermResult
            pendingPermResult = null
            cb?.success(FluidCloudManager.getStatus(this))
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyRefreshRate()
        FluidCloudManager.ensureChannels(this)
        soundEngine = BaSoundEngine(this)
    }

    override fun onResume() {
        super.onResume()
        applyRefreshRate()
    }

    override fun onDestroy() {
        stopAllAudio()
        soundEngine?.release()
        soundEngine = null
        try {
            systemTts?.shutdown()
        } catch (_: Throwable) {}
        systemTts = null
        super.onDestroy()
    }

    private fun notifyTtsDone() {
        mainHandler.post {
            try {
                deviceChannel?.invokeMethod("onTtsDone", null)
            } catch (_: Throwable) {}
        }
    }

    private fun stopAllAudio() {
        try {
            mediaPlayer?.let { mp ->
                if (mp.isPlaying) mp.stop()
                mp.release()
            }
        } catch (_: Throwable) {}
        mediaPlayer = null
        try {
            systemTts?.stop()
        } catch (_: Throwable) {}
    }

    private fun playAudioBase64(b64: String, speed: Float, result: MethodChannel.Result) {
        stopAllAudio()
        if (b64.isEmpty()) {
            result.error("EMPTY_AUDIO", "Audio payload is empty", null)
            return
        }
        try {
            val bytes = Base64.decode(b64, Base64.DEFAULT)
            val file = File(cacheDir, "tts_current.mp3")
            file.writeBytes(bytes)
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                setDataSource(file.absolutePath)
                prepare()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && speed != 1.0f) {
                    try {
                        playbackParams = PlaybackParams().setSpeed(speed)
                    } catch (_: Throwable) {}
                }
                setOnCompletionListener {
                    try { it.release() } catch (_: Throwable) {}
                    if (mediaPlayer === it) mediaPlayer = null
                    notifyTtsDone()
                }
                setOnErrorListener { player, _, _ ->
                    try { player.release() } catch (_: Throwable) {}
                    if (mediaPlayer === player) mediaPlayer = null
                    notifyTtsDone()
                    true
                }
                start()
            }
            mediaPlayer = mp
            result.success(true)
        } catch (e: Throwable) {
            stopAllAudio()
            result.error("PLAY_FAILED", e.message, null)
        }
    }

    private fun speakWithSystemTts(text: String, speed: Float, result: MethodChannel.Result) {
        stopAllAudio()
        if (text.isBlank()) {
            result.success(false)
            return
        }
        val runSpeak = {
            try {
                systemTts?.setLanguage(Locale.SIMPLIFIED_CHINESE)
                systemTts?.setSpeechRate(speed)
                systemTts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "ai_pulse_utt")
                result.success(true)
            } catch (e: Throwable) {
                result.error("SYS_TTS_FAIL", e.message, null)
            }
        }
        if (systemTts != null && systemTtsReady) {
            runSpeak()
            return
        }
        systemTts = TextToSpeech(this) { status ->
            systemTtsReady = (status == TextToSpeech.SUCCESS)
            if (systemTtsReady) {
                systemTts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {}
                    override fun onDone(utteranceId: String?) = notifyTtsDone()
                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) = notifyTtsDone()
                })
                runSpeak()
            } else {
                result.error("SYS_TTS_INIT", "System TTS init failed", null)
            }
        }
    }

    private fun applyRefreshRate() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val curDisplay = display ?: return
            val lp = window.attributes
            if (lockHighRefreshRate) {
                val activeMode = curDisplay.mode
                val bestMode = curDisplay.supportedModes
                    .filter {
                        it.physicalWidth == activeMode.physicalWidth &&
                            it.physicalHeight == activeMode.physicalHeight
                    }
                    .maxByOrNull { it.refreshRate }
                    ?: activeMode

                if (lp.preferredDisplayModeId != bestMode.modeId ||
                    lp.preferredRefreshRate != bestMode.refreshRate
                ) {
                    lp.preferredDisplayModeId = bestMode.modeId
                    lp.preferredRefreshRate = bestMode.refreshRate
                    window.attributes = lp
                }
            } else {
                if (lp.preferredDisplayModeId != 0 || lp.preferredRefreshRate != 0f) {
                    lp.preferredDisplayModeId = 0
                    lp.preferredRefreshRate = 0f
                    window.attributes = lp
                }
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            window.frameRateBoostOnTouchEnabled = lockHighRefreshRate
        }
    }

    @Suppress("DEPRECATION")
    private fun getVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val mgr = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            mgr?.defaultVibrator
        } else {
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerVibration(durationMs: Long, amplitude: Int, pattern: String) {
        val vibrator = getVibrator() ?: return
        if (!vibrator.hasVibrator()) return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = when (pattern) {
                    "doubleError" -> {
                        val a1 = (amplitude * 0.95f).toInt().coerceIn(1, 255)
                        val a2 = amplitude.coerceIn(1, 255)
                        VibrationEffect.createWaveform(
                            longArrayOf(0, durationMs, 42, durationMs + 6),
                            intArrayOf(0, a1, 0, a2),
                            -1
                        )
                    }
                    "doubleSuccess" -> {
                        val a1 = (amplitude * 0.72f).toInt().coerceIn(1, 255)
                        val a2 = amplitude.coerceIn(1, 255)
                        VibrationEffect.createWaveform(
                            longArrayOf(0, durationMs, 34, durationMs + 4),
                            intArrayOf(0, a1, 0, a2),
                            -1
                        )
                    }
                    "gachaBurst" -> {
                        val a1 = (amplitude * 0.55f).toInt().coerceIn(1, 255)
                        val a2 = (amplitude * 0.85f).toInt().coerceIn(1, 255)
                        val a3 = amplitude.coerceIn(1, 255)
                        VibrationEffect.createWaveform(
                            longArrayOf(0, 14, 24, 18, 28, 34),
                            intArrayOf(0, a1, 0, a2, 0, a3),
                            -1
                        )
                    }
                    else -> VibrationEffect.createOneShot(durationMs, amplitude)
                }
                vibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(durationMs)
            }
        } catch (_: Throwable) {
            // Gracefully ignore if device restricts vibration in DND/battery saver
        }
    }
}
