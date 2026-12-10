package com.example.ai_pulse

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.ZipInputStream
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.sin

/**
 * 碧蓝档案（Blue Archive）风格原生低延迟音效引擎（<5ms SoundPool）：
 * - 默认使用 44.1kHz 程序化合成清脆电子玻璃音效（零版权风险、零安装包体积膨胀）
 * - 同时支持用户从手机本地导入自定义音频覆盖任意音效槽位
 */
class BaSoundEngine(private val context: Context) {
    companion object {
        private const val SAMPLE_RATE = 44100
        val ALL_KEYS = listOf(
            "click",
            "select",
            "page",
            "correct",
            "wrong",
            "gacha_ssr",
            "celebrate",
            "boot",
        )
    }

    private val soundPool: SoundPool = SoundPool.Builder()
        .setMaxStreams(8)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()

    private val soundIds = mutableMapOf<String, Int>()
    private val loadedIds = mutableSetOf<Int>()
    private var lastUiPlayTimeMs: Long = 0L
    private var lastUiStreamId: Int = 0
    @Volatile var enabled: Boolean = true
    @Volatile var volume: Float = 0.75f

    init {
        soundPool.setOnLoadCompleteListener { _, sampleId, status ->
            if (status == 0) {
                synchronized(loadedIds) {
                    loadedIds.add(sampleId)
                }
            }
        }
        Thread {
            ensureSynthesizedDefaults()
            loadAllSlots()
        }.start()
    }

    private fun defaultDir(): File = File(context.cacheDir, "ba_sfx_v1").apply {
        if (!exists()) mkdirs()
    }

    private fun customDir(): File = File(context.filesDir, "custom_sfx").apply {
        if (!exists()) mkdirs()
    }

    private fun customFileFor(key: String): File? {
        val dir = customDir()
        return dir.listFiles()?.firstOrNull { it.name.startsWith("${key}_") && it.length() > 0 }
    }

    private fun ensureSynthesizedDefaults() {
        val dir = defaultDir()
        writeIfMissing(File(dir, "click.wav")) { synthGlassClick() }
        writeIfMissing(File(dir, "select.wav")) { synthCrystalSelect() }
        writeIfMissing(File(dir, "page.wav")) { synthAiryPage() }
        writeIfMissing(File(dir, "correct.wav")) { synthSparkleCorrect() }
        writeIfMissing(File(dir, "wrong.wav")) { synthSoftWrong() }
        writeIfMissing(File(dir, "gacha_ssr.wav")) { synthGachaSsr() }
        writeIfMissing(File(dir, "celebrate.wav")) { synthCelebrateChord() }
        writeIfMissing(File(dir, "boot.wav")) { synthShittimBoot() }
    }

    private fun writeIfMissing(file: File, generator: () -> ShortArray) {
        if (file.exists() && file.length() > 44) return
        try {
            val pcm = generator()
            writeWav(file, pcm)
        } catch (_: Throwable) {}
    }

    private fun loadAllSlots() {
        for (key in ALL_KEYS) {
            reloadSlot(key)
        }
    }

    fun reloadSlot(key: String) {
        if (key !in ALL_KEYS) return
        val file = customFileFor(key) ?: File(defaultDir(), "$key.wav")
        if (!file.exists()) return
        try {
            val oldId = soundIds[key]
            if (oldId != null) {
                soundPool.unload(oldId)
                synchronized(loadedIds) { loadedIds.remove(oldId) }
            }
            val id = soundPool.load(file.absolutePath, 1)
            soundIds[key] = id
        } catch (_: Throwable) {}
    }

    fun clearCustomSlot(key: String) {
        customDir().listFiles()?.forEach { f ->
            if (f.name.startsWith("${key}_")) f.delete()
        }
        reloadSlot(key)
    }

    fun clearAllCustomSlots() {
        customDir().listFiles()?.forEach { it.delete() }
        loadAllSlots()
    }

    fun getCustomSlotPaths(): Map<String, String> {
        val out = mutableMapOf<String, String>()
        for (key in ALL_KEYS) {
            customFileFor(key)?.let { out[key] = it.absolutePath }
        }
        return out
    }

    /**
     * Imports a user-supplied .zip SFX skin pack safely (Zip Slip protected, <=3MB per entry).
     * Automatically maps filenames (and common aliases) to all 8 BaSoundEngine slots.
     */
    fun importSfxPackZip(inputStream: InputStream): Map<String, Any> {
        val allowedExts = setOf("wav", "ogg", "mp3", "m4a")
        val maxEntryBytes = 3 * 1024 * 1024L
        val aliases = mapOf(
            "click" to "click",
            "tap" to "click",
            "button" to "click",
            "confirm" to "click",
            "select" to "select",
            "tab" to "select",
            "switch" to "select",
            "page" to "page",
            "swipe" to "page",
            "flip" to "page",
            "correct" to "correct",
            "ok" to "correct",
            "pass" to "correct",
            "hit" to "correct",
            "wrong" to "wrong",
            "error" to "wrong",
            "fail" to "wrong",
            "miss" to "wrong",
            "gacha_ssr" to "gacha_ssr",
            "gacha" to "gacha_ssr",
            "ssr" to "gacha_ssr",
            "pink" to "gacha_ssr",
            "celebrate" to "celebrate",
            "victory" to "celebrate",
            "clear" to "celebrate",
            "levelup" to "celebrate",
            "boot" to "boot",
            "login" to "boot",
            "start" to "boot",
            "intro" to "boot",
        )

        val dir = customDir()
        val matched = mutableListOf<String>()
        val paths = mutableMapOf<String, String>()
        val ts = System.currentTimeMillis()

        ZipInputStream(inputStream).use { zis ->
            var entry = zis.nextEntry
            while (entry != null) {
                if (!entry.isDirectory) {
                    // Use basename only to prevent Zip Slip path traversal
                    val rawName = entry.name.replace('\\', '/').substringAfterLast('/')
                    if (rawName.isNotEmpty() && !rawName.startsWith(".") && !rawName.startsWith("__MACOSX")) {
                        val ext = rawName.substringAfterLast('.', "").lowercase()
                        val stem = rawName.substringBeforeLast('.', rawName)
                            .lowercase()
                            .replace(Regex("[^a-z0-9_]"), "")
                        val slot = aliases[stem]
                        if (slot != null && ext in allowedExts) {
                            val outBuf = ByteArrayOutputStream()
                            val tmp = ByteArray(8192)
                            var total = 0L
                            var exceeded = false
                            while (true) {
                                val read = zis.read(tmp)
                                if (read <= 0) break
                                total += read
                                if (total > maxEntryBytes) {
                                    exceeded = true
                                    break
                                }
                                outBuf.write(tmp, 0, read)
                            }
                            if (!exceeded && total > 0L) {
                                dir.listFiles()?.forEach { old ->
                                    if (old.name.startsWith("${slot}_")) old.delete()
                                }
                                val dest = File(dir, "${slot}_${ts}.$ext")
                                FileOutputStream(dest).use { it.write(outBuf.toByteArray()) }
                                reloadSlot(slot)
                                if (slot !in matched) matched.add(slot)
                                paths[slot] = dest.absolutePath
                            }
                        }
                    }
                }
                zis.closeEntry()
                entry = zis.nextEntry
            }
        }
        return mapOf(
            "matchedSlots" to matched,
            "paths" to getCustomSlotPaths(),
        )
    }

    fun play(key: String) {
        if (!enabled || volume <= 0.01f) return
        val id = soundIds[key] ?: return
        val ready = synchronized(loadedIds) { loadedIds.contains(id) }
        if (!ready) return

        val now = android.os.SystemClock.elapsedRealtime()
        val isUiTap = key == "click" || key == "select" || key == "page"
        synchronized(this) {
            if (isUiTap) {
                // 75ms debounce eliminates double-fire when wrapper + onTap both trigger haptics
                if (now - lastUiPlayTimeMs < 75L) return
                lastUiPlayTimeMs = now
            } else {
                // Higher-priority feedback (correct/wrong/gacha_ssr/celebrate) cleanly replaces any overlapping tap click
                if (lastUiStreamId != 0 && now - lastUiPlayTimeMs < 110L) {
                    try {
                        soundPool.stop(lastUiStreamId)
                    } catch (_: Throwable) {}
                }
            }
            val v = volume.coerceIn(0f, 1f)
            val stream = soundPool.play(id, v, v, if (isUiTap) 1 else 2, 0, 1.0f)
            if (isUiTap) {
                lastUiStreamId = stream
            }
        }
    }

    fun release() {
        try {
            soundPool.release()
        } catch (_: Throwable) {}
    }

    // ---------- BA-Style Crystal Glass & Tactical UI Synthesizers ----------

    private fun synthGlassClick(): ShortArray {
        val len = (SAMPLE_RATE * 0.042).toInt()
        val out = ShortArray(len)
        for (i in 0 until len) {
            val t = i.toDouble() / SAMPLE_RATE
            val env = exp(-t * 95.0) * min(1.0, t / 0.002)
            val f1 = 1520.0 + 740.0 * exp(-t * 140.0)
            val s = 0.62 * sin(2 * PI * f1 * t) +
                0.30 * sin(2 * PI * (f1 * 2.0) * t) +
                0.12 * sin(2 * PI * 3680.0 * t)
            out[i] = (s * env * 22000).toInt().coerceIn(-32767, 32767).toShort()
        }
        return out
    }

    private fun synthCrystalSelect(): ShortArray {
        val len = (SAMPLE_RATE * 0.030).toInt()
        val out = ShortArray(len)
        for (i in 0 until len) {
            val t = i.toDouble() / SAMPLE_RATE
            val env = exp(-t * 125.0) * min(1.0, t / 0.0015)
            val s = 0.70 * sin(2 * PI * 1980.0 * t) +
                0.28 * sin(2 * PI * 3960.0 * t)
            out[i] = (s * env * 18500).toInt().coerceIn(-32767, 32767).toShort()
        }
        return out
    }

    private fun synthAiryPage(): ShortArray {
        val len = (SAMPLE_RATE * 0.068).toInt()
        val out = ShortArray(len)
        var phase = 0.0
        for (i in 0 until len) {
            val t = i.toDouble() / SAMPLE_RATE
            val p = i.toDouble() / len
            val freq = 920.0 + 980.0 * p
            phase += 2 * PI * freq / SAMPLE_RATE
            val env = sin(PI * p) * exp(-t * 24.0)
            val s = 0.72 * sin(phase) + 0.22 * sin(phase * 1.5)
            out[i] = (s * env * 16000).toInt().coerceIn(-32767, 32767).toShort()
        }
        return out
    }

    private fun synthSparkleCorrect(): ShortArray {
        // Bright sparkling C6 -> E6 -> G6 chime
        val notes = doubleArrayOf(1046.50, 1318.51, 1567.98)
        return synthArpeggio(notes, stepSec = 0.052, noteDurSec = 0.16, amp = 19500.0)
    }

    private fun synthSoftWrong(): ShortArray {
        // Soft muted low double pulse (never harsh)
        val notes = doubleArrayOf(311.13, 233.08)
        val len = (SAMPLE_RATE * 0.22).toInt()
        val out = DoubleArray(len)
        for ((idx, freq) in notes.withIndex()) {
            val start = (idx * 0.085 * SAMPLE_RATE).toInt()
            val dur = (0.12 * SAMPLE_RATE).toInt()
            for (j in 0 until dur) {
                val pos = start + j
                if (pos >= len) break
                val t = j.toDouble() / SAMPLE_RATE
                val env = exp(-t * 22.0) * min(1.0, t / 0.004)
                val wave = 0.75 * sin(2 * PI * freq * t) + 0.25 * sin(2 * PI * freq * 1.5 * t)
                out[pos] += wave * env * 16500.0
            }
        }
        return ShortArray(len) { out[it].toInt().coerceIn(-32767, 32767).toShort() }
    }

    private fun synthGachaSsr(): ShortArray {
        // Iconic luminous rising pentatonic crystal sparkle (Blue -> Pink reversal!)
        val notes = doubleArrayOf(1046.50, 1174.66, 1318.51, 1567.98, 1760.00, 2093.00)
        return synthArpeggio(notes, stepSec = 0.058, noteDurSec = 0.24, amp = 18500.0)
    }

    private fun synthCelebrateChord(): ShortArray {
        // Triumphant victory fanfare G5 -> C6 -> E6 -> G6 -> C7
        val notes = doubleArrayOf(783.99, 1046.50, 1318.51, 1567.98, 2093.00)
        return synthArpeggio(notes, stepSec = 0.068, noteDurSec = 0.28, amp = 19000.0)
    }

    private fun synthShittimBoot(): ShortArray {
        // Airy luminous Shittim Chest login crystal chime (E6 -> B6 -> E7)
        val notes = doubleArrayOf(1318.51, 1975.53, 2637.02)
        return synthArpeggio(notes, stepSec = 0.072, noteDurSec = 0.30, amp = 14500.0)
    }

    private fun synthArpeggio(
        notes: DoubleArray,
        stepSec: Double,
        noteDurSec: Double,
        amp: Double,
    ): ShortArray {
        val totalSec = stepSec * (notes.size - 1) + noteDurSec + 0.04
        val len = (SAMPLE_RATE * totalSec).toInt()
        val mix = DoubleArray(len)
        for ((idx, freq) in notes.withIndex()) {
            val start = (idx * stepSec * SAMPLE_RATE).toInt()
            val dur = (noteDurSec * SAMPLE_RATE).toInt()
            for (j in 0 until dur) {
                val pos = start + j
                if (pos >= len) break
                val t = j.toDouble() / SAMPLE_RATE
                val env = exp(-t * 14.0) * min(1.0, t / 0.003)
                val s = 0.68 * sin(2 * PI * freq * t) +
                    0.22 * sin(2 * PI * freq * 2.0 * t) +
                    0.10 * sin(2 * PI * freq * 3.0 * t)
                mix[pos] += s * env * amp
            }
        }
        return ShortArray(len) { mix[it].toInt().coerceIn(-32767, 32767).toShort() }
    }

    private fun writeWav(file: File, pcm: ShortArray) {
        val dataSize = pcm.size * 2
        val buf = ByteArrayOutputStream(44 + dataSize)
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(36 + dataSize)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16) // PCM chunk size
        header.putShort(1) // AudioFormat = PCM
        header.putShort(1) // Mono
        header.putInt(SAMPLE_RATE)
        header.putInt(SAMPLE_RATE * 2) // ByteRate
        header.putShort(2) // BlockAlign
        header.putShort(16) // BitsPerSample
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(dataSize)
        buf.write(header.array())

        val dataBuf = ByteBuffer.allocate(dataSize).order(ByteOrder.LITTLE_ENDIAN)
        for (sample in pcm) {
            dataBuf.putShort(sample)
        }
        buf.write(dataBuf.array())
        FileOutputStream(file).use { it.write(buf.toByteArray()) }
    }
}
