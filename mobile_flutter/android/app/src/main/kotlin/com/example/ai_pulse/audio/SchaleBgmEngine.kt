package com.example.ai_pulse.audio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import com.example.ai_pulse.MainActivity
import com.example.ai_pulse.R
import java.io.File
import java.io.FileOutputStream

/**
 * Native Schale BGM Engine:
 * - Dual-MediaPlayer smooth crossfade (~420ms)
 * - Automatic Audio Focus handling (coexists peacefully with music apps & calls)
 * - Smooth Audio Ducking (~22% gain) when BreezeBlue / System TTS speaks
 * - Lock-screen & notification shade MediaSession controls (separate ID from Fluid Cloud)
 */
class SchaleBgmEngine(private val context: Context) {
    companion object {
        const val CHANNEL_BGM_PLAYER = "schale_bgm_player_v1"
        const val NOTIF_ID_BGM = 9142
        const val ACTION_PREV = "com.example.ai_pulse.BGM_PREV"
        const val ACTION_TOGGLE = "com.example.ai_pulse.BGM_TOGGLE"
        const val ACTION_NEXT = "com.example.ai_pulse.BGM_NEXT"
        const val ACTION_CLOSE = "com.example.ai_pulse.BGM_CLOSE"

        @Volatile
        private var instance: SchaleBgmEngine? = null

        fun getInstance(context: Context): SchaleBgmEngine {
            return instance ?: synchronized(this) {
                instance ?: SchaleBgmEngine(context.applicationContext).also { instance = it }
            }
        }

        fun peekInstance(): SchaleBgmEngine? = instance
    }

    interface Listener {
        fun onControlAction(action: String)
        fun onTrackCompleted(path: String)
        fun onPlaybackStateChanged(state: Map<String, Any?>)
    }

    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private var focusRequest: AudioFocusRequest? = null

    private var activePlayer: MediaPlayer? = null
    private var fadingPlayer: MediaPlayer? = null
    private var mediaSession: MediaSession? = null
    private var cachedArt: Bitmap? = null

    @Volatile var listener: Listener? = null
    @Volatile var backgroundPlayback: Boolean = true

    private var currentPath: String? = null
    private var currentTitle: String = "SCHALE Jukebox"
    private var currentArtist: String = "蔚蓝智档 · 夏莱随身听"
    private var currentSceneLabel: String = "夏莱大厅"
    private var loopSingle: Boolean = true
    private var userVolume: Float = 0.55f
    private var isDuckedByTts: Boolean = false
    private var isDuckedBySystem: Boolean = false
    private var currentDuckGain: Float = 1.0f
    private var crossfadeGain: Float = 1.0f
    private var pausedByLifecycle: Boolean = false
    private var pausedByTransientFocus: Boolean = false

    private val duckRampRunnable = object : Runnable {
        override fun run() {
            val target = if (isDuckedByTts || isDuckedBySystem) 0.22f else 1.0f
            val diff = target - currentDuckGain
            if (kotlin.math.abs(diff) <= 0.04f) {
                currentDuckGain = target
                applyEffectiveVolume()
                return
            }
            currentDuckGain += diff * 0.35f
            applyEffectiveVolume()
            mainHandler.postDelayed(this, 28L)
        }
    }

    private var fadeStep = 0
    private val crossfadeRunnable = object : Runnable {
        override fun run() {
            fadeStep++
            val progress = (fadeStep / 14f).coerceIn(0f, 1f)
            crossfadeGain = progress
            applyEffectiveVolume()

            val old = fadingPlayer
            if (old != null) {
                val oldVol = (userVolume * currentDuckGain * (1f - progress)).coerceIn(0f, 1f)
                try {
                    old.setVolume(oldVol, oldVol)
                } catch (_: Throwable) {}
                if (progress >= 1f) {
                    releasePlayerQuietly(old)
                    fadingPlayer = null
                }
            }
            if (progress < 1f) {
                mainHandler.postDelayed(this, 30L)
            }
        }
    }

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                pausedByTransientFocus = false
                pause(keepNotification = true)
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                if (isPlaying()) {
                    pausedByTransientFocus = true
                    pause(keepNotification = true)
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                isDuckedBySystem = true
                startDuckRamp()
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                isDuckedBySystem = false
                startDuckRamp()
                if (pausedByTransientFocus) {
                    pausedByTransientFocus = false
                    resume()
                }
            }
        }
    }

    init {
        ensureNotificationChannel()
        initMediaSession()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = appContext.getSystemService(NotificationManager::class.java) ?: return
        val ch = NotificationChannel(
            CHANNEL_BGM_PLAYER,
            "夏莱学习 BGM 播放器",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "锁屏与通知栏学习背景音乐播放控制（上一首 / 暂停 / 下一首）"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        nm.createNotificationChannel(ch)
    }

    private fun initMediaSession() {
        try {
            val session = MediaSession(appContext, "SchaleBgmSession").apply {
                setCallback(object : MediaSession.Callback() {
                    override fun onPlay() {
                        mainHandler.post { resume() }
                    }

                    override fun onPause() {
                        mainHandler.post { pause(keepNotification = true) }
                    }

                    override fun onSkipToNext() {
                        mainHandler.post { listener?.onControlAction("next") }
                    }

                    override fun onSkipToPrevious() {
                        mainHandler.post { listener?.onControlAction("prev") }
                    }

                    override fun onStop() {
                        mainHandler.post { stop() }
                    }

                    override fun onSeekTo(pos: Long) {
                        mainHandler.post { seekTo(pos.toInt()) }
                    }
                })
                isActive = false
            }
            mediaSession = session
        } catch (_: Throwable) {}
    }

    fun playTrack(
        path: String,
        title: String,
        artist: String,
        sceneLabel: String,
        loopSingle: Boolean,
        volume: Float? = null,
    ): Boolean {
        val file = File(path)
        if (!file.exists() || file.length() <= 0L) return false

        this.currentTitle = title.ifBlank { file.nameWithoutExtension }
        this.currentArtist = artist.ifBlank { "SCHALE 随身听" }
        this.currentSceneLabel = sceneLabel.ifBlank { "夏莱大厅" }
        this.loopSingle = loopSingle
        if (volume != null) {
            this.userVolume = volume.coerceIn(0f, 1f)
        }
        pausedByLifecycle = false
        pausedByTransientFocus = false

        // Same track already loaded -> just resume cleanly
        val existing = activePlayer
        if (existing != null && currentPath == path) {
            try {
                existing.isLooping = loopSingle
                if (!existing.isPlaying) {
                    requestAudioFocus()
                    existing.start()
                }
                applyEffectiveVolume()
                updateMediaSessionAndNotification(playing = true)
                emitState()
                return true
            } catch (_: Throwable) {
                releasePlayerQuietly(existing)
                activePlayer = null
            }
        }

        if (!requestAudioFocus()) {
            // Even if focus isn't immediately granted, allow explicit user playback
        }

        // Move current active player into smooth fade-out slot
        mainHandler.removeCallbacks(crossfadeRunnable)
        releasePlayerQuietly(fadingPlayer)
        fadingPlayer = activePlayer
        activePlayer = null

        return try {
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(file.absolutePath)
                isLooping = loopSingle
                prepare()
                setOnCompletionListener { completed ->
                    if (completed === activePlayer && !this@SchaleBgmEngine.loopSingle) {
                        val donePath = currentPath ?: path
                        updateMediaSessionAndNotification(playing = false)
                        emitState()
                        listener?.onTrackCompleted(donePath)
                    }
                }
                setOnErrorListener { bad, _, _ ->
                    if (bad === activePlayer) {
                        releasePlayerQuietly(bad)
                        activePlayer = null
                        updateMediaSessionAndNotification(playing = false)
                        emitState()
                    }
                    true
                }
                setVolume(0f, 0f)
                start()
            }

            activePlayer = mp
            currentPath = path
            fadeStep = 0
            crossfadeGain = if (fadingPlayer != null) 0f else 0.35f
            mainHandler.post(crossfadeRunnable)
            updateMediaSessionAndNotification(playing = true)
            emitState()
            true
        } catch (_: Throwable) {
            releasePlayerQuietly(fadingPlayer)
            fadingPlayer = null
            emitState()
            false
        }
    }

    fun pause(keepNotification: Boolean = true) {
        val mp = activePlayer ?: return
        try {
            if (mp.isPlaying) mp.pause()
        } catch (_: Throwable) {}
        if (keepNotification) {
            updateMediaSessionAndNotification(playing = false)
        } else {
            cancelNotification()
        }
        emitState()
    }

    fun resume(): Boolean {
        val mp = activePlayer ?: return false
        return try {
            requestAudioFocus()
            if (!mp.isPlaying) {
                mp.start()
                applyEffectiveVolume()
            }
            pausedByLifecycle = false
            updateMediaSessionAndNotification(playing = true)
            emitState()
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun togglePlayPause(): Boolean {
        return if (isPlaying()) {
            pause(keepNotification = true)
            false
        } else {
            resume()
        }
    }

    fun stop() {
        mainHandler.removeCallbacks(crossfadeRunnable)
        mainHandler.removeCallbacks(duckRampRunnable)
        releasePlayerQuietly(fadingPlayer)
        fadingPlayer = null
        releasePlayerQuietly(activePlayer)
        activePlayer = null
        pausedByLifecycle = false
        pausedByTransientFocus = false
        abandonAudioFocus()
        cancelNotification()
        try {
            mediaSession?.isActive = false
        } catch (_: Throwable) {}
        emitState()
    }

    fun seekTo(positionMs: Int) {
        val mp = activePlayer ?: return
        try {
            val dur = mp.duration.coerceAtLeast(0)
            val target = positionMs.coerceIn(0, dur)
            mp.seekTo(target)
            updateMediaSessionAndNotification(playing = mp.isPlaying)
            emitState()
        } catch (_: Throwable) {}
    }

    fun setVolume(volume: Float) {
        userVolume = volume.coerceIn(0f, 1f)
        applyEffectiveVolume()
        emitState()
    }

    fun setLoopSingle(loop: Boolean) {
        loopSingle = loop
        try {
            activePlayer?.isLooping = loop
        } catch (_: Throwable) {}
    }

    fun setDuckedByTts(ducked: Boolean) {
        if (isDuckedByTts == ducked) return
        isDuckedByTts = ducked
        startDuckRamp()
    }

    fun onActivityBackgrounded() {
        if (!backgroundPlayback && isPlaying()) {
            pausedByLifecycle = true
            pause(keepNotification = false)
        }
    }

    fun onActivityForegrounded() {
        if (pausedByLifecycle) {
            pausedByLifecycle = false
            resume()
        }
    }

    fun handleNotificationAction(action: String) {
        when (action) {
            ACTION_TOGGLE -> {
                if (activePlayer != null) {
                    togglePlayPause()
                } else {
                    listener?.onControlAction("toggle")
                }
            }
            ACTION_NEXT -> listener?.onControlAction("next")
            ACTION_PREV -> listener?.onControlAction("prev")
            ACTION_CLOSE -> {
                stop()
                listener?.onControlAction("stop")
            }
        }
    }

    fun isPlaying(): Boolean {
        return try {
            activePlayer?.isPlaying == true
        } catch (_: Throwable) {
            false
        }
    }

    fun getStateMap(): Map<String, Any?> {
        val mp = activePlayer
        val playing = isPlaying()
        val pos = try {
            mp?.currentPosition ?: 0
        } catch (_: Throwable) {
            0
        }
        val dur = try {
            mp?.duration ?: 0
        } catch (_: Throwable) {
            0
        }
        return mapOf(
            "playing" to playing,
            "path" to currentPath,
            "title" to currentTitle,
            "artist" to currentArtist,
            "positionMs" to pos.coerceAtLeast(0),
            "durationMs" to dur.coerceAtLeast(0),
            "volume" to userVolume.toDouble(),
            "ducked" to (isDuckedByTts || isDuckedBySystem),
            "backgroundPlayback" to backgroundPlayback,
        )
    }

    fun importAudioUri(uri: Uri): Map<String, Any>? {
        return try {
            val dir = File(appContext.filesDir, "bgm_library").apply {
                if (!exists()) mkdirs()
            }
            val displayName = queryDisplayName(uri) ?: "track_${System.currentTimeMillis()}.mp3"
            val ext = displayName.substringAfterLast('.', "mp3")
                .lowercase()
                .replace(Regex("[^a-z0-9]"), "")
                .ifEmpty { "mp3" }
            val id = "local_${System.currentTimeMillis()}_${(Math.random() * 9999).toInt()}"
            val dest = File(dir, "$id.$ext")

            appContext.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(dest).use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            if (!dest.exists() || dest.length() <= 0L) return null

            var title = displayName.substringBeforeLast('.').ifBlank { displayName }
            var artist = "本地导入"
            var durationMs = 0

            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(dest.absolutePath)
                val metaTitle = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE)
                val metaArtist = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST)
                val metaDur = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                if (!metaTitle.isNullOrBlank()) title = metaTitle.trim()
                if (!metaArtist.isNullOrBlank()) artist = metaArtist.trim()
                durationMs = metaDur?.toIntOrNull() ?: 0
            } catch (_: Throwable) {
            } finally {
                try {
                    retriever.release()
                } catch (_: Throwable) {}
            }

            mapOf(
                "id" to id,
                "title" to title,
                "artist" to artist,
                "path" to dest.absolutePath,
                "durationMs" to durationMs,
                "isBuiltIn" to false,
            )
        } catch (_: Throwable) {
            null
        }
    }

    fun deleteLocalTrackFile(path: String) {
        try {
            val file = File(path)
            val libDir = File(appContext.filesDir, "bgm_library").canonicalPath
            if (file.exists() && file.canonicalPath.startsWith(libDir)) {
                if (currentPath == path) {
                    stop()
                }
                file.delete()
            }
        } catch (_: Throwable) {}
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            appContext.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                }
        } catch (_: Throwable) {
            null
        }
    }

    private fun startDuckRamp() {
        mainHandler.removeCallbacks(duckRampRunnable)
        mainHandler.post(duckRampRunnable)
    }

    private fun applyEffectiveVolume() {
        val v = (userVolume * currentDuckGain * crossfadeGain).coerceIn(0f, 1f)
        try {
            activePlayer?.setVolume(v, v)
        } catch (_: Throwable) {}
    }

    private fun requestAudioFocus(): Boolean {
        val am = audioManager ?: return true
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .setAcceptsDelayedFocusGain(true)
                    .setOnAudioFocusChangeListener(focusChangeListener, mainHandler)
                    .build()
                focusRequest = req
                am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(
                    focusChangeListener,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN,
                ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            }
        } catch (_: Throwable) {
            true
        }
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
                focusRequest = null
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(focusChangeListener)
            }
        } catch (_: Throwable) {}
    }

    private fun getArtBitmap(): Bitmap? {
        cachedArt?.let { return it }
        return try {
            BitmapFactory.decodeResource(appContext.resources, R.mipmap.ic_launcher)?.also {
                cachedArt = it
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun updateMediaSessionAndNotification(playing: Boolean) {
        val mp = activePlayer
        val pos = try {
            mp?.currentPosition?.toLong() ?: 0L
        } catch (_: Throwable) {
            0L
        }
        val dur = try {
            mp?.duration?.toLong() ?: 0L
        } catch (_: Throwable) {
            0L
        }

        try {
            mediaSession?.apply {
                isActive = true
                setMetadata(
                    MediaMetadata.Builder()
                        .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
                        .putString(MediaMetadata.METADATA_KEY_ARTIST, "$currentArtist · $currentSceneLabel")
                        .putLong(MediaMetadata.METADATA_KEY_DURATION, dur)
                        .apply { getArtBitmap()?.let { putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, it) } }
                        .build()
                )
                val actions = PlaybackState.ACTION_PLAY or
                    PlaybackState.ACTION_PAUSE or
                    PlaybackState.ACTION_PLAY_PAUSE or
                    PlaybackState.ACTION_SKIP_TO_NEXT or
                    PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                    PlaybackState.ACTION_SEEK_TO or
                    PlaybackState.ACTION_STOP
                val pbState = if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED
                setPlaybackState(
                    PlaybackState.Builder()
                        .setActions(actions)
                        .setState(pbState, pos, if (playing) 1.0f else 0f)
                        .build()
                )
            }
        } catch (_: Throwable) {}

        // Post MediaStyle notification for lock-screen & notification shade controls
        try {
            val nm = appContext.getSystemService(NotificationManager::class.java) ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                if (appContext.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                    android.content.pm.PackageManager.PERMISSION_GRANTED
                ) {
                    return
                }
            }

            val openIntent = Intent(appContext, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPi = PendingIntent.getActivity(
                appContext,
                9140,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val prevPi = actionPendingIntent(ACTION_PREV, 9141)
            val togglePi = actionPendingIntent(ACTION_TOGGLE, 9142)
            val nextPi = actionPendingIntent(ACTION_NEXT, 9143)
            val closePi = actionPendingIntent(ACTION_CLOSE, 9144)

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(appContext, CHANNEL_BGM_PLAYER)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(appContext)
            }

            builder
                .setSmallIcon(R.drawable.ic_schale_status)
                .setContentTitle(currentTitle)
                .setContentText("$currentArtist · $currentSceneLabel")
                .setSubText("SCHALE 随身听")
                .setContentIntent(openPi)
                .setDeleteIntent(closePi)
                .setOngoing(playing)
                .setOnlyAlertOnce(true)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .addAction(
                    Notification.Action.Builder(
                        android.R.drawable.ic_media_previous,
                        "上一首",
                        prevPi,
                    ).build()
                )
                .addAction(
                    Notification.Action.Builder(
                        if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                        if (playing) "暂停" else "播放",
                        togglePi,
                    ).build()
                )
                .addAction(
                    Notification.Action.Builder(
                        android.R.drawable.ic_media_next,
                        "下一首",
                        nextPi,
                    ).build()
                )

            getArtBitmap()?.let { builder.setLargeIcon(it) }

            val sessionToken = mediaSession?.sessionToken
            if (sessionToken != null) {
                val style = Notification.MediaStyle()
                    .setMediaSession(sessionToken)
                    .setShowActionsInCompactView(0, 1, 2)
                builder.style = style
            }

            nm.notify(NOTIF_ID_BGM, builder.build())
        } catch (_: Throwable) {}
    }

    private fun actionPendingIntent(action: String, reqCode: Int): PendingIntent {
        val intent = Intent(appContext, BgmActionReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            appContext,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun cancelNotification() {
        try {
            val nm = appContext.getSystemService(NotificationManager::class.java)
            nm?.cancel(NOTIF_ID_BGM)
        } catch (_: Throwable) {}
    }

    private fun emitState() {
        val snapshot = getStateMap()
        mainHandler.post {
            listener?.onPlaybackStateChanged(snapshot)
        }
    }

    private fun releasePlayerQuietly(mp: MediaPlayer?) {
        if (mp == null) return
        try {
            if (mp.isPlaying) mp.stop()
        } catch (_: Throwable) {}
        try {
            mp.release()
        } catch (_: Throwable) {}
    }
}
