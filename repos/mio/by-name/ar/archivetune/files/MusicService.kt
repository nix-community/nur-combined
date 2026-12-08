package moe.rukamori.archivetune.playback

import android.content.ContentResolver
import android.content.Context
import android.net.ConnectivityManager
import androidx.datastore.preferences.DesktopPreferenceStore
import androidx.media3.common.Commands
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.Timeline
import androidx.media3.common.TrackSelectionParameters
import androidx.media3.common.VideoSize
import androidx.media3.datasource.cache.Cache
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import moe.rukamori.archivetune.canvas.CanvasPlaybackUseCase
import moe.rukamori.archivetune.constants.AudioQuality
import moe.rukamori.archivetune.constants.HISTORY_DURATION_DEFAULT
import moe.rukamori.archivetune.constants.HISTORY_DURATION_MAX
import moe.rukamori.archivetune.constants.HISTORY_DURATION_MIN
import moe.rukamori.archivetune.constants.HistoryDuration
import moe.rukamori.archivetune.constants.PauseListenHistoryKey
import moe.rukamori.archivetune.db.MusicDatabase
import moe.rukamori.archivetune.db.entities.Event
import moe.rukamori.archivetune.extensions.metadata
import moe.rukamori.archivetune.extensions.toMediaItem
import moe.rukamori.archivetune.innertube.YouTube
import moe.rukamori.archivetune.models.ActiveOutputDevice
import moe.rukamori.archivetune.models.MediaMetadata
import moe.rukamori.archivetune.models.PlayerOutputDevice
import moe.rukamori.archivetune.playback.bitperfect.BitPerfectFallback
import moe.rukamori.archivetune.playback.bitperfect.BitPerfectStatus
import moe.rukamori.archivetune.playback.queues.ListQueue
import moe.rukamori.archivetune.playback.queues.Queue
import moe.rukamori.archivetune.playback.queues.YouTubeQueue
import moe.rukamori.archivetune.together.TogetherSessionState
import moe.rukamori.archivetune.utils.YTPlayerUtils
import java.awt.EventQueue
import java.io.BufferedReader
import java.io.BufferedWriter
import java.io.File
import java.net.UnixDomainSocketAddress
import java.nio.channels.Channels
import java.nio.channels.SocketChannel
import java.nio.charset.StandardCharsets
import java.time.LocalDateTime
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicBoolean

/*
 * Desktop playback service replacing Android's MediaSessionService.
 * DesktopPlayerImpl provides reactive playback state, queue handling, history
 * tracking, and audio playback through an integrated mpv IPC backend.
 */
class MusicService {
    class MusicBinder internal constructor(val service: MusicService)

    interface DesktopPlayer : Player {
        val currentMetadata: MediaMetadata?
    }

    class DesktopTimeline(val items: List<MediaItem>) : Timeline() {
        override val windowCount: Int get() = items.size
        override val periodCount: Int get() = items.size

        override fun getWindow(windowIndex: Int, window: Window): Window {
            val item = items.getOrNull(windowIndex) ?: return window
            window.mediaItem = item
            window.firstPeriodIndex = windowIndex
            window.lastPeriodIndex = windowIndex
            val dur = (item.metadata?.duration?.toLong()?.times(1000L))
                ?: (item.mediaMetadata.duration?.takeIf { it > 0 })
                ?: 0L
            window.durationMs = if (dur > 0) dur else 180_000L
            return window
        }

        override fun getNextWindowIndex(windowIndex: Int, repeatMode: Int, shuffleModeEnabled: Boolean): Int =
            when {
                windowIndex + 1 < items.size -> windowIndex + 1
                repeatMode == Player.REPEAT_MODE_ALL && items.isNotEmpty() -> 0
                else -> -1
            }

        override fun getPreviousWindowIndex(windowIndex: Int, repeatMode: Int, shuffleModeEnabled: Boolean): Int =
            when {
                windowIndex - 1 >= 0 -> windowIndex - 1
                repeatMode == Player.REPEAT_MODE_ALL && items.isNotEmpty() -> items.size - 1
                else -> -1
            }
    }

    class DesktopMpvPlayer(
        private val onPlaybackStateChanged: (isPlaying: Boolean) -> Unit,
        private val onPositionChanged: (posMs: Long) -> Unit,
        private val onDurationChanged: (durMs: Long) -> Unit,
        private val onTrackEnded: () -> Unit,
        private val onNextRequested: (() -> Unit)? = null,
        private val onPreviousRequested: (() -> Unit)? = null,
        private val onTrackStarted: (() -> Unit)? = null,
        private val onTrackReady: (() -> Unit)? = null,
    ) {
        companion object {
            private val ipcJson = Json { ignoreUnknownKeys = true }

            fun findMpvExecutable(): String? {
                val configured = System.getProperty("archivetune.mpv.path") ?: System.getenv("ARCHIVETUNE_MPV_PATH")
                if (!configured.isNullOrBlank() && File(configured).canExecute()) return configured

                val pathDirs = (System.getenv("PATH") ?: "").split(File.pathSeparator)
                for (dir in pathDirs) {
                    val candidate = File(dir, "mpv")
                    if (candidate.canExecute()) return candidate.absolutePath
                }

                return listOf(
                    "/run/current-system/sw/bin/mpv",
                    "/nix/var/nix/profiles/default/bin/mpv",
                    "/opt/homebrew/bin/mpv",
                    "/usr/local/bin/mpv",
                    "/usr/bin/mpv",
                ).firstOrNull { File(it).canExecute() }
            }
        }

        private var process: Process? = null
        private var socketChannel: SocketChannel? = null
        private var writer: BufferedWriter? = null
        private var socketFile: File? = null
        private var targetVolumePct: Int = 100
        private var targetSpeed: Float = 1.0f

        @Volatile var currentPositionMs: Long = 0L; private set
        @Volatile var durationMs: Long = 0L; private set
        @Volatile var isPlaying: Boolean = false; private set
        @Volatile var isConnected: Boolean = false; private set

        private val lock = Any()
        private var shutdownHookRegistered = false

        private fun sendCommand(vararg args: Any) {
            val array = JsonArray(
                args.map { arg ->
                    when (arg) {
                        is Boolean -> JsonPrimitive(arg)
                        is Number -> JsonPrimitive(arg)
                        else -> JsonPrimitive(arg.toString())
                    }
                },
            )
            val msg = JsonObject(mapOf("command" to array)).toString() + "\n"
            synchronized(lock) {
                try {
                    writer?.write(msg)
                    writer?.flush()
                } catch (t: Throwable) {
                    System.err.println("[ArchiveTune/Audio] ERROR sending mpv IPC command: ${t.message}")
                }
            }
        }

        private fun cleanupLocked() {
            runCatching { socketChannel?.close() }
            runCatching { process?.destroy() }
            runCatching { socketFile?.delete() }
            socketChannel = null
            writer = null
            process = null
            isConnected = false
        }

        private fun ensureStarted() {
            synchronized(lock) {
                if (process?.isAlive == true && isConnected) return
                cleanupLocked()

                val mpv = findMpvExecutable()
                if (mpv == null) {
                    System.err.println("[ArchiveTune/Audio] ERROR: mpv executable not found on system")
                    return
                }

                try {
                    val runtimeDir = android.content.DesktopStoragePaths.runtimeDir.apply { mkdirs() }
                    val sock = File(runtimeDir, "archivetune-mpv-${ProcessHandle.current().pid()}.sock")
                    sock.delete()
                    socketFile = sock

                    val proc = ProcessBuilder(
                        mpv,
                        "--idle=yes",
                        "--no-video",
                        "--no-terminal",
                        "--input-ipc-server=${sock.absolutePath}",
                        "--script-opts=mpris-instance_name=archivetune",
                    ).redirectErrorStream(true).start()
                    process = proc

                    Thread({
                        runCatching {
                            proc.inputStream.bufferedReader().useLines { lines ->
                                lines.forEach { line -> System.err.println("[ArchiveTune/mpv] $line") }
                            }
                        }
                    }, "mpv-logger").apply { isDaemon = true; start() }

                    val deadline = System.currentTimeMillis() + 5_000L
                    var channel: SocketChannel? = null
                    while (System.currentTimeMillis() < deadline && proc.isAlive) {
                        if (sock.exists()) {
                            channel = runCatching {
                                SocketChannel.open(UnixDomainSocketAddress.of(sock.toPath()))
                            }.getOrNull()
                            if (channel != null) break
                        }
                        Thread.sleep(50)
                    }

                    if (channel == null) {
                        System.err.println("[ArchiveTune/Audio] ERROR: Timed out waiting for mpv IPC socket: ${sock.absolutePath}")
                        cleanupLocked()
                        return
                    }

                    socketChannel = channel
                    writer = BufferedWriter(Channels.newWriter(channel, StandardCharsets.UTF_8))
                    isConnected = true

                    val reader = BufferedReader(Channels.newReader(channel, StandardCharsets.UTF_8))
                    Thread({
                        try {
                            var line = reader.readLine()
                            while (line != null) {
                                handleIpcMessage(line)
                                line = reader.readLine()
                            }
                        } catch (_: Throwable) {
                        } finally {
                            isConnected = false
                        }
                    }, "mpv-ipc-reader").apply { isDaemon = true; start() }

                    sendCommand("observe_property", 1, "time-pos")
                    sendCommand("observe_property", 2, "pause")
                    sendCommand("observe_property", 3, "duration")
                    sendCommand("observe_property", 4, "idle-active")
                    sendCommand("observe_property", 5, "playlist-pos")
                    sendCommand("set_property", "volume", targetVolumePct)
                    if (targetSpeed != 1.0f) {
                        sendCommand("set_property", "speed", targetSpeed.toDouble())
                    }

                    if (!shutdownHookRegistered) {
                        shutdownHookRegistered = true
                        Runtime.getRuntime().addShutdownHook(Thread { release() })
                    }
                } catch (t: Throwable) {
                    System.err.println("[ArchiveTune/Audio] ERROR starting mpv: ${t.message}")
                    cleanupLocked()
                }
            }
        }

        fun load(
            url: String,
            startPosMs: Long,
            playWhenReady: Boolean,
            hasNext: Boolean = false,
            metadata: MediaMetadata? = null,
        ) {
            ensureStarted()
            // Reset stale counters so the UI does not display the outgoing track's clock while loading.
            currentPositionMs = 0L
            durationMs = 0L
            sendCommand("loadfile", url, "replace")
            if (startPosMs > 0) {
                sendCommand("seek", startPosMs / 1000.0, "absolute")
            }
            if (metadata != null) {
                val title = metadata.title
                val artist = metadata.artists.joinToString(", ") { it.name }
                val album = metadata.album?.title.orEmpty()
                if (title.isNotEmpty()) {
                    sendCommand("set_property", "file-local-options/force-media-title", title)
                }
                fun mpvPair(key: String, value: String): String? {
                    if (value.isEmpty()) return null
                    val bytes = value.toByteArray(StandardCharsets.UTF_8)
                    return "$key=%${bytes.size}%$value"
                }
                val metaTag = listOfNotNull(
                    mpvPair("title", title),
                    mpvPair("artist", artist),
                    mpvPair("album", album),
                ).joinToString(",")
                if (metaTag.isNotEmpty()) {
                    sendCommand("set_property", "file-local-options/metadata", metaTag)
                }
            }
            if (hasNext) {
                sendCommand("loadfile", "null://", "append")
            }
            sendCommand("set_property", "pause", !playWhenReady)
        }

        fun play() {
            ensureStarted()
            sendCommand("set_property", "pause", false)
            isPlaying = true
            onPlaybackStateChanged(true)
        }

        fun pause() {
            if (isConnected) sendCommand("set_property", "pause", true)
            isPlaying = false
            onPlaybackStateChanged(false)
        }

        fun seekTo(posMs: Long) {
            ensureStarted()
            sendCommand("seek", posMs / 1000.0, "absolute")
            currentPositionMs = posMs
            onPositionChanged(posMs)
        }

        fun setVolume(vol: Float) {
            targetVolumePct = (vol.coerceIn(0f, 1f) * 100).toInt()
            if (isConnected) sendCommand("set_property", "volume", targetVolumePct)
        }

        fun setSpeed(speed: Float) {
            targetSpeed = speed.coerceIn(0.25f, 4.0f)
            if (isConnected) sendCommand("set_property", "speed", targetSpeed.toDouble())
        }

        fun stop() {
            if (isConnected) sendCommand("stop")
            isPlaying = false
            currentPositionMs = 0L
            durationMs = 0L
            onPlaybackStateChanged(false)
        }

        fun release() {
            synchronized(lock) {
                if (isConnected) runCatching { sendCommand("quit") }
                cleanupLocked()
            }
        }

        private fun handleIpcMessage(line: String) {
            val obj = runCatching { ipcJson.parseToJsonElement(line).jsonObject }.getOrNull() ?: return
            val event = obj["event"]?.jsonPrimitive?.contentOrNull ?: return
            when (event) {
                "property-change" -> {
                    val data = obj["data"]?.jsonPrimitive
                    when (obj["name"]?.jsonPrimitive?.contentOrNull) {
                        "time-pos" -> data?.doubleOrNull?.takeIf { it >= 0.0 }?.let { secs ->
                            val posMs = (secs * 1000.0).toLong()
                            currentPositionMs = posMs
                            onPositionChanged(posMs)
                        }
                        "pause" -> data?.booleanOrNull?.let { paused ->
                            val playing = !paused
                            if (isPlaying != playing) {
                                isPlaying = playing
                                onPlaybackStateChanged(playing)
                            }
                        }
                        "duration" -> data?.doubleOrNull?.takeIf { it > 0.0 }?.let { secs ->
                            val durMs = (secs * 1000.0).toLong()
                            durationMs = durMs
                            onDurationChanged(durMs)
                        }
                        "playlist-pos" -> {
                            if ((data?.intOrNull ?: -1) > 0) onNextRequested?.invoke()
                        }
                    }
                }
                "end-file" -> {
                    if (obj["reason"]?.jsonPrimitive?.contentOrNull == "eof") onTrackEnded()
                }
                "playback-restart" -> onTrackStarted?.invoke()
                "file-loaded" -> onTrackReady?.invoke()
            }
        }
    }

    class DesktopPlayerImpl(private val service: MusicService) : DesktopPlayer {
        val listeners = CopyOnWriteArrayList<Player.Listener>()
        val mediaItems = mutableListOf<MediaItem>()

        override var currentMediaItemIndex: Int = -1
            private set

        private var _timeline: Timeline = Timeline.EMPTY
        override val currentTimeline: Timeline get() = _timeline

        override val mediaItemCount: Int get() = mediaItems.size
        override val currentMediaItem: MediaItem? get() = mediaItems.getOrNull(currentMediaItemIndex)
        override val currentMetadata: MediaMetadata?
            get() = currentMediaItem?.metadata ?: service.currentMediaMetadata.value

        internal fun runOnMain(block: () -> Unit) {
            if (EventQueue.isDispatchThread()) block() else EventQueue.invokeLater(block)
        }

        private inline fun notifyListeners(action: (Player.Listener) -> Unit) {
            listeners.forEach(action)
        }

        private var lastNextReqTime = 0L
        private var loadTrackJob: Job? = null

        private val mpvPlayer = DesktopMpvPlayer(
            onPlaybackStateChanged = { playing ->
                runOnMain {
                    if (_isPlaying != playing) {
                        _isPlaying = playing
                        if (playing) playStartTime = System.currentTimeMillis()
                        service.historyTracker.onPlaybackStateChanged(playing)
                        notifyListeners {
                            it.onPlaybackStateChanged(playbackState)
                            it.onIsPlayingChanged(playing)
                        }
                    }
                }
            },
            onPositionChanged = { posMs ->
                // Ignore events from the outgoing file while a new URL is still being resolved.
                if (!trackLoadPending) {
                    pausedPosition = posMs
                    playStartTime = System.currentTimeMillis()
                }
            },
            onTrackStarted = {
                runOnMain {
                    trackLoadPending = false
                    playStartTime = System.currentTimeMillis()
                }
            },
            onTrackReady = {
                runOnMain {
                    if (playbackState != Player.STATE_IDLE) {
                        playbackState = Player.STATE_READY
                        notifyListeners { it.onPlaybackStateChanged(playbackState) }
                    }
                }
            },
            onDurationChanged = { _ -> },
            onTrackEnded = {
                runOnMain {
                    service.historyTracker.finalizeCurrentSession()
                    when {
                        repeatMode == Player.REPEAT_MODE_ONE && currentMediaItemIndex in mediaItems.indices -> {
                            // mpv is idle after EOF, so reload the current track rather than seeking.
                            pausedPosition = 0L
                            playStartTime = System.currentTimeMillis()
                            val id = currentMediaId()
                            if (id != null) {
                                service.historyTracker.onMediaItemTransition(id)
                                loadTrack(id, 0L)
                            }
                        }
                        hasNextMediaItem() -> seekToNext()
                        repeatMode == Player.REPEAT_MODE_ALL && mediaItems.isNotEmpty() -> seekTo(0, 0L)
                        else -> stop()
                    }
                }
            },
            onNextRequested = {
                runOnMain {
                    val now = System.currentTimeMillis()
                    if (now - lastNextReqTime > 500L) {
                        lastNextReqTime = now
                        if (hasNextMediaItem() || (repeatMode == Player.REPEAT_MODE_ALL && mediaItems.isNotEmpty())) {
                            seekToNext()
                        }
                    }
                }
            },
            onPreviousRequested = { runOnMain { seekToPrevious() } },
        )

        private fun checkQueueContinuation() {
            if (mediaItems.isNotEmpty() && currentMediaItemIndex >= mediaItems.size - 3) {
                service.loadMoreQueueItems()
            }
        }

        private fun currentMediaId(): String? {
            val item = currentMediaItem
            return item?.metadata?.id?.takeIf { it.isNotBlank() }
                ?: item?.mediaId?.takeIf { it.isNotBlank() }
                ?: service.currentMediaMetadata.value?.id?.takeIf { it.isNotBlank() }
        }

        private fun syncCurrentMetadata(item: MediaItem?) {
            val meta = item?.metadata
            if (meta != null) {
                service.currentMediaMetadata.value = meta
            } else if (item != null && item.mediaId.isNotBlank()) {
                service.currentMediaMetadata.value = MediaMetadata(
                    id = item.mediaId,
                    title = item.mediaMetadata.title?.toString() ?: "Unknown",
                    artists = listOfNotNull(
                        item.mediaMetadata.artist?.toString()?.let { MediaMetadata.Artist(id = null, name = it) },
                    ),
                    duration = ((item.mediaMetadata.duration ?: 0L) / 1000L).toInt(),
                    thumbnailUrl = item.mediaMetadata.artworkUri?.toString()
                        ?: "https://i.ytimg.com/vi/${item.mediaId}/hqdefault.jpg",
                )
            }
        }

        @Volatile private var currentPlayingId: String? = null
        @Volatile private var trackLoadPending: Boolean = false

        private fun loadTrack(mediaId: String, startPositionMs: Long) {
            checkQueueContinuation()
            val cleanId = mediaId.trim().removePrefix("song/")
            if (cleanId.isBlank()) return

            loadTrackJob?.cancel()
            currentPlayingId = cleanId
            trackLoadPending = true
            if (playbackState != Player.STATE_BUFFERING) {
                playbackState = Player.STATE_BUFFERING
                notifyListeners { it.onPlaybackStateChanged(playbackState) }
            }

            // Capture player state on the caller thread before hopping to IO.
            val hasNext = hasNextMediaItem() || (repeatMode == Player.REPEAT_MODE_ALL && mediaItems.size > 1)
            val meta = currentMetadata

            loadTrackJob = service.serviceScope.launch(Dispatchers.IO) {
                var finalUrl = if (
                    cleanId.startsWith("http://") ||
                    cleanId.startsWith("https://") ||
                    cleanId.startsWith("file://") ||
                    cleanId.startsWith("/")
                ) {
                    cleanId
                } else {
                    "https://www.youtube.com/watch?v=$cleanId"
                }

                if (finalUrl.startsWith("https://www.youtube.com/watch?v=")) {
                    try {
                        withTimeoutOrNull(8_000L) {
                            val resp = YTPlayerUtils.playerResponseForPlayback(
                                videoId = cleanId,
                                audioQuality = AudioQuality.AUTO,
                                connectivityManager = ConnectivityManager(),
                            )
                            val streamUrl = resp.getOrNull()?.streamUrl
                            if (!streamUrl.isNullOrBlank()) {
                                finalUrl = streamUrl
                            }
                        }
                    } catch (e: CancellationException) {
                        throw e
                    } catch (t: Throwable) {
                        System.err.println("[ArchiveTune/Audio] Stream resolution warning: ${t.message}")
                    }
                }

                if (!isActive || currentPlayingId != cleanId) return@launch
                mpvPlayer.load(finalUrl, startPositionMs, playWhenReady, hasNext = hasNext, metadata = meta)
            }
        }

        override var playWhenReady: Boolean = false
            set(value) {
                val changed = field != value
                field = value
                if (value) {
                    if (mediaItems.isNotEmpty() && !_isPlaying) {
                        _isPlaying = true
                        playStartTime = System.currentTimeMillis()
                        service.historyTracker.onPlaybackStateChanged(true)
                        if (!trackLoadPending) mpvPlayer.play()
                        notifyListeners { it.onIsPlayingChanged(true) }
                    }
                } else if (_isPlaying) {
                    pausedPosition = currentPosition
                    _isPlaying = false
                    service.historyTracker.onPlaybackStateChanged(false)
                    mpvPlayer.pause()
                    notifyListeners { it.onIsPlayingChanged(false) }
                }
                if (changed) {
                    notifyListeners {
                        it.onPlayWhenReadyChanged(value, Player.PLAY_WHEN_READY_CHANGE_REASON_USER_REQUEST)
                    }
                }
            }

        override var playbackState: Int = Player.STATE_IDLE
            private set

        @Volatile private var _isPlaying: Boolean = false
        override val isPlaying: Boolean get() = _isPlaying
        override val isLoading: Boolean get() = playbackState == Player.STATE_BUFFERING

        @Volatile private var playStartTime: Long = 0L
        @Volatile private var pausedPosition: Long = 0L

        override val currentPosition: Long
            get() {
                if (trackLoadPending) return pausedPosition
                val mpvPos = mpvPlayer.currentPositionMs
                if (mpvPos > 0) return mpvPos
                if (!_isPlaying) return pausedPosition
                val pos = pausedPosition + (System.currentTimeMillis() - playStartTime).coerceAtLeast(0L)
                val dur = duration
                return if (dur > 0 && pos >= dur) dur else pos
            }

        override val duration: Long
            get() {
                val mpvDur = mpvPlayer.durationMs
                if (mpvDur > 0) return mpvDur
                val dur = currentMetadata?.duration
                if (dur != null && dur > 0) return dur.toLong() * 1000L
                return 180_000L
            }

        override val bufferedPosition: Long get() = duration
        override val totalBufferedDuration: Long get() = duration
        override val bufferedPercentage: Int get() = 100

        override var repeatMode: Int = Player.REPEAT_MODE_OFF
            set(value) {
                field = value
                notifyListeners { it.onRepeatModeChanged(value) }
            }

        private val shuffledIndices = mutableListOf<Int>()

        private fun rebuildShuffleIndices() {
            shuffledIndices.clear()
            shuffledIndices.addAll(mediaItems.indices)
            shuffledIndices.shuffle()
            val curr = currentMediaItemIndex
            if (curr in mediaItems.indices) {
                shuffledIndices.remove(curr)
                shuffledIndices.add(0, curr)
            }
        }

        override var shuffleModeEnabled: Boolean = false
            set(value) {
                field = value
                if (value) rebuildShuffleIndices() else shuffledIndices.clear()
                notifyListeners { it.onShuffleModeEnabledChanged(value) }
            }

        override var playbackParameters: PlaybackParameters = PlaybackParameters.DEFAULT
            set(value) {
                field = value
                mpvPlayer.setSpeed(value.speed)
                notifyListeners { it.onPlaybackParametersChanged(value) }
            }

        override var trackSelectionParameters: TrackSelectionParameters = TrackSelectionParameters()
        override var volume: Float = 1.0f
            set(value) {
                field = value
                mpvPlayer.setVolume(value)
                notifyListeners { it.onVolumeChanged(value) }
            }

        override val audioSessionId: Int get() = 0
        override val availableCommands: Commands = Commands()
        override val videoSize: VideoSize? get() = null
        override val playerError: PlaybackException? get() = null
        override val isInitialized: Boolean get() = true
        override val pauseAtEndOfMediaItems: Boolean get() = false
        override val maxSeekToPreviousPosition: Long get() = 3000L
        override val isCurrentMediaItemLive: Boolean get() = false
        override val isCurrentMediaItemSeekable: Boolean get() = true
        override val isCurrentMediaItemDynamic: Boolean get() = false

        override val nextMediaItemIndex: Int
            get() {
                if (mediaItems.isEmpty()) return -1
                if (shuffleModeEnabled && shuffledIndices.size == mediaItems.size) {
                    val pos = shuffledIndices.indexOf(currentMediaItemIndex)
                    if (pos in 0 until shuffledIndices.size - 1) return shuffledIndices[pos + 1]
                    return if (repeatMode == Player.REPEAT_MODE_ALL) shuffledIndices[0] else -1
                }
                if (currentMediaItemIndex + 1 < mediaItems.size) return currentMediaItemIndex + 1
                return if (repeatMode == Player.REPEAT_MODE_ALL) 0 else -1
            }

        override val previousMediaItemIndex: Int
            get() {
                if (mediaItems.isEmpty()) return -1
                if (shuffleModeEnabled && shuffledIndices.size == mediaItems.size) {
                    val pos = shuffledIndices.indexOf(currentMediaItemIndex)
                    if (pos > 0) return shuffledIndices[pos - 1]
                    return if (repeatMode == Player.REPEAT_MODE_ALL) shuffledIndices.last() else -1
                }
                if (currentMediaItemIndex > 0) return currentMediaItemIndex - 1
                return if (repeatMode == Player.REPEAT_MODE_ALL) mediaItems.size - 1 else -1
            }

        override fun hasNextMediaItem(): Boolean = nextMediaItemIndex != -1
        override fun hasPreviousMediaItem(): Boolean = previousMediaItemIndex != -1
        override fun hasNext(): Boolean = hasNextMediaItem()
        override fun hasPrevious(): Boolean = hasPreviousMediaItem()

        override fun isCommandAvailable(command: Int): Boolean = when (command) {
            Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM, Player.COMMAND_SEEK_TO_NEXT -> hasNextMediaItem()
            Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM, Player.COMMAND_SEEK_TO_PREVIOUS -> hasPreviousMediaItem()
            else -> true
        }

        override fun prepare() {
            if (playbackState == Player.STATE_IDLE && mediaItems.isNotEmpty()) {
                playbackState = Player.STATE_READY
                notifyListeners { it.onPlaybackStateChanged(playbackState) }
            }
        }

        override fun play() {
            prepare()
            playWhenReady = true
        }

        override fun pause() {
            playWhenReady = false
        }

        override fun togglePlayPause() {
            if (_isPlaying) pause() else play()
        }

        override fun toggleRepeatMode() {
            repeatMode = when (repeatMode) {
                Player.REPEAT_MODE_OFF -> Player.REPEAT_MODE_ALL
                Player.REPEAT_MODE_ALL -> Player.REPEAT_MODE_ONE
                else -> Player.REPEAT_MODE_OFF
            }
        }

        override fun stop() {
            loadTrackJob?.cancel()
            loadTrackJob = null
            service.historyTracker.finalizeCurrentSession()
            pause()
            playbackState = Player.STATE_IDLE
            currentPlayingId = null
            trackLoadPending = false
            mpvPlayer.stop()
            notifyListeners { it.onPlaybackStateChanged(playbackState) }
        }

        override fun release() {
            stop()
            mpvPlayer.release()
            listeners.clear()
        }

        override fun seekToDefaultPosition() = seekTo(0L)
        override fun seekToDefaultPosition(mediaItemIndex: Int) = seekTo(mediaItemIndex, 0L)
        override fun seekTo(positionMs: Long) = seekTo(currentMediaItemIndex, positionMs)

        override fun seekTo(mediaItemIndex: Int, positionMs: Long) {
            if (mediaItemIndex !in mediaItems.indices) return
            val itemChanged = currentMediaItemIndex != mediaItemIndex
            currentMediaItemIndex = mediaItemIndex
            pausedPosition = positionMs
            playStartTime = System.currentTimeMillis()
            val item = currentMediaItem
            syncCurrentMetadata(item)
            if (itemChanged) {
                val targetId = currentMediaId().orEmpty()
                service.historyTracker.onMediaItemTransition(targetId)
                loadTrack(targetId, positionMs)
                notifyListeners { it.onMediaItemTransition(item, Player.MEDIA_ITEM_TRANSITION_REASON_SEEK) }
            } else {
                mpvPlayer.seekTo(positionMs)
            }
            val posInfo = Player.PositionInfo(mediaItemIndex, positionMs, item)
            notifyListeners { it.onPositionDiscontinuity(posInfo, posInfo, Player.DISCONTINUITY_REASON_SEEK) }
        }

        override fun seekToPrevious() {
            if (currentPosition > maxSeekToPreviousPosition || previousMediaItemIndex == -1) {
                seekTo(0L)
            } else {
                seekTo(previousMediaItemIndex, 0L)
            }
        }

        override fun seekToNext() {
            when {
                nextMediaItemIndex != -1 -> seekTo(nextMediaItemIndex, 0L)
                repeatMode == Player.REPEAT_MODE_ALL && mediaItems.isNotEmpty() -> seekTo(0, 0L)
            }
        }

        override fun seekToPreviousMediaItem() = seekToPrevious()
        override fun seekToNextMediaItem() = seekToNext()

        override fun setMediaItem(mediaItem: MediaItem) = setMediaItems(listOf(mediaItem))
        override fun setMediaItem(mediaItem: MediaItem, resetPosition: Boolean) =
            setMediaItems(listOf(mediaItem), resetPosition)
        override fun setMediaItems(mediaItems: List<MediaItem>) = setMediaItems(mediaItems, 0, 0L)
        override fun setMediaItems(mediaItems: List<MediaItem>, resetPosition: Boolean) =
            setMediaItems(mediaItems, 0, if (resetPosition) 0L else currentPosition)

        override fun setMediaItems(mediaItems: List<MediaItem>, startIndex: Int, startPositionMs: Long) {
            val previousId = currentMediaId()
            this.mediaItems.clear()
            this.mediaItems.addAll(mediaItems)
            currentMediaItemIndex = if (this.mediaItems.isNotEmpty()) startIndex.coerceIn(this.mediaItems.indices) else -1
            if (shuffleModeEnabled) rebuildShuffleIndices()
            _timeline = DesktopTimeline(this.mediaItems.toList())
            pausedPosition = startPositionMs
            playStartTime = System.currentTimeMillis()
            playbackState = if (this.mediaItems.isNotEmpty()) Player.STATE_READY else Player.STATE_IDLE

            val item = currentMediaItem
            syncCurrentMetadata(item)
            notifyListeners {
                it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED)
                it.onMediaItemTransition(item, Player.MEDIA_ITEM_TRANSITION_REASON_PLAYLIST_CHANGED)
                it.onPlaybackStateChanged(playbackState)
            }

            val newId = currentMediaId()
            service.historyTracker.onMediaItemTransition(newId)
            if (newId != null && (newId != previousId || newId != currentPlayingId)) {
                loadTrack(newId, startPositionMs)
            }
        }

        override fun addMediaItem(mediaItem: MediaItem) = addMediaItems(listOf(mediaItem))
        override fun addMediaItem(index: Int, mediaItem: MediaItem) = addMediaItems(index, listOf(mediaItem))
        override fun addMediaItems(mediaItems: List<MediaItem>) = addMediaItems(this.mediaItems.size, mediaItems)

        override fun addMediaItems(index: Int, mediaItems: List<MediaItem>) {
            val insertAt = index.coerceIn(0, this.mediaItems.size)
            this.mediaItems.addAll(insertAt, mediaItems)
            if (currentMediaItemIndex >= insertAt && mediaItems.isNotEmpty()) {
                currentMediaItemIndex += mediaItems.size
            }
            if (shuffleModeEnabled) rebuildShuffleIndices()
            _timeline = DesktopTimeline(this.mediaItems.toList())
            if (currentMediaItemIndex == -1 && this.mediaItems.isNotEmpty()) {
                currentMediaItemIndex = 0
                val item = currentMediaItem
                syncCurrentMetadata(item)
                val newId = currentMediaId()
                service.historyTracker.onMediaItemTransition(newId)
                notifyListeners { it.onMediaItemTransition(item, Player.MEDIA_ITEM_TRANSITION_REASON_PLAYLIST_CHANGED) }
                if (newId != null && newId != currentPlayingId) {
                    loadTrack(newId, 0L)
                }
            }
            notifyListeners { it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) }
        }

        override fun removeMediaItem(index: Int) = removeMediaItems(index, index + 1)

        override fun removeMediaItems(fromIndex: Int, toIndex: Int) {
            if (fromIndex !in 0 until toIndex || toIndex > mediaItems.size) return
            val removedCurrent = currentMediaItemIndex in fromIndex until toIndex
            mediaItems.subList(fromIndex, toIndex).clear()
            if (mediaItems.isEmpty()) {
                clearMediaItems()
                return
            }
            if (removedCurrent) {
                currentMediaItemIndex = fromIndex.coerceIn(mediaItems.indices)
            } else if (currentMediaItemIndex >= toIndex) {
                currentMediaItemIndex -= (toIndex - fromIndex)
            }
            if (shuffleModeEnabled) rebuildShuffleIndices()
            _timeline = DesktopTimeline(mediaItems.toList())
            if (removedCurrent) {
                val item = currentMediaItem
                syncCurrentMetadata(item)
                val newId = currentMediaId()
                service.historyTracker.onMediaItemTransition(newId)
                notifyListeners { it.onMediaItemTransition(item, Player.MEDIA_ITEM_TRANSITION_REASON_PLAYLIST_CHANGED) }
                if (newId != null) loadTrack(newId, 0L)
            }
            notifyListeners { it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) }
        }

        override fun clearMediaItems() {
            loadTrackJob?.cancel()
            loadTrackJob = null
            service.historyTracker.finalizeCurrentSession()
            service.historyTracker.onMediaItemTransition(null)
            mediaItems.clear()
            shuffledIndices.clear()
            _timeline = Timeline.EMPTY
            currentMediaItemIndex = -1
            pausedPosition = 0L
            currentPlayingId = null
            trackLoadPending = false
            playbackState = Player.STATE_IDLE
            mpvPlayer.stop()
            service.currentMediaMetadata.value = null
            notifyListeners {
                it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED)
                it.onMediaItemTransition(null, Player.MEDIA_ITEM_TRANSITION_REASON_PLAYLIST_CHANGED)
                it.onPlaybackStateChanged(playbackState)
            }
        }

        override fun moveMediaItem(currentIndex: Int, newIndex: Int) {
            if (currentIndex !in mediaItems.indices || newIndex !in mediaItems.indices || currentIndex == newIndex) return
            val item = mediaItems.removeAt(currentIndex)
            mediaItems.add(newIndex, item)
            if (currentMediaItemIndex == currentIndex) {
                currentMediaItemIndex = newIndex
            } else if (currentMediaItemIndex in minOf(currentIndex, newIndex)..maxOf(currentIndex, newIndex)) {
                currentMediaItemIndex += if (currentIndex < newIndex) -1 else 1
            }
            if (shuffleModeEnabled) rebuildShuffleIndices()
            _timeline = DesktopTimeline(mediaItems.toList())
            notifyListeners { it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) }
        }

        override fun moveMediaItems(fromIndex: Int, toIndex: Int, newIndex: Int) {
            if (fromIndex !in 0 until toIndex || toIndex > mediaItems.size) return
            val moved = mediaItems.subList(fromIndex, toIndex).toList()
            mediaItems.subList(fromIndex, toIndex).clear()
            val insertAt = newIndex.coerceIn(0, mediaItems.size)
            mediaItems.addAll(insertAt, moved)
            if (shuffleModeEnabled) rebuildShuffleIndices()
            _timeline = DesktopTimeline(mediaItems.toList())
            notifyListeners { it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) }
        }

        override fun replaceMediaItem(index: Int, mediaItem: MediaItem) {
            if (index !in mediaItems.indices) return
            mediaItems[index] = mediaItem
            _timeline = DesktopTimeline(mediaItems.toList())
            if (index == currentMediaItemIndex) syncCurrentMetadata(mediaItem)
            notifyListeners { it.onTimelineChanged(_timeline, Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) }
        }

        override fun replaceMediaItems(fromIndex: Int, toIndex: Int, mediaItems: List<MediaItem>) {
            removeMediaItems(fromIndex, toIndex)
            addMediaItems(fromIndex, mediaItems)
        }

        override fun getMediaItemAt(index: Int): MediaItem = mediaItems[index]
        override fun setPlaybackSpeed(speed: Float) {
            playbackParameters = PlaybackParameters(speed)
        }

        override fun setShuffleOrder(shuffleOrder: Any) {}
        override fun setVideoSurface(surface: Any?) {}
        override fun clearVideoSurface(surface: Any?) {}
        override fun clearVideoSurface() {}
        override fun setVideoSurfaceTexture(surfaceTexture: Any?) {}
        override fun clearVideoSurfaceTexture() {}
        override fun setPauseAtEndOfMediaItems(pauseAtEndOfMediaItems: Boolean) {}

        override fun addListener(listener: Player.Listener) {
            listeners.addIfAbsent(listener)
        }

        override fun removeListener(listener: Player.Listener) {
            listeners.remove(listener)
        }
    }

    class DesktopHistoryTracker(
        private val scope: CoroutineScope,
        private val getPlayer: () -> DesktopPlayer,
        private val getCurrentMetadata: () -> MediaMetadata?,
    ) {
        private var currentMediaId: String? = null
        private var sessionToken: Long = 0L
        private var accumulatedPlayMs: Long = 0L
        private var startedAtElapsedMs: Long? = null
        private var eventId: Long? = null
        private var immediateRecorded: Boolean = false
        private var finalized: Boolean = false
        private var insertResult: CompletableDeferred<Long?>? = null

        private fun historyThresholdMs(): Long {
            val duration = runCatching {
                DesktopPreferenceStore.currentPreferences[HistoryDuration]
            }.getOrNull() ?: HISTORY_DURATION_DEFAULT
            return duration.coerceIn(HISTORY_DURATION_MIN, HISTORY_DURATION_MAX).toLong() * 1000L
        }

        private fun isHistoryPaused(): Boolean =
            runCatching { DesktopPreferenceStore.currentPreferences[PauseListenHistoryKey] }.getOrNull() ?: false

        private fun currentPlayedMs(): Long =
            accumulatedPlayMs + (startedAtElapsedMs?.let { (System.currentTimeMillis() - it).coerceAtLeast(0L) } ?: 0L)

        private fun resetSession() {
            sessionToken++
            accumulatedPlayMs = 0L
            startedAtElapsedMs = null
            eventId = null
            immediateRecorded = false
            finalized = false
            insertResult = null
        }

        @Synchronized
        fun onMediaItemTransition(newMediaId: String?) {
            val normalized = newMediaId?.trim()?.removePrefix("song/")?.takeIf { it.isNotEmpty() }
            if (normalized == currentMediaId && sessionToken != 0L && !finalized) {
                refreshSongMetadata()
                return
            }
            finalizeCurrentSession()
            currentMediaId = normalized
            resetSession()
            updatePlaybackState(getPlayer().isPlaying)
        }

        @Synchronized
        fun onPlaybackStateChanged(isPlaying: Boolean) {
            updatePlaybackState(isPlaying)
        }

        private fun updatePlaybackState(isPlaying: Boolean) {
            val mediaId = currentMediaId ?: return
            if (isHistoryPaused()) {
                startedAtElapsedMs = null
                return
            }
            if (finalized) {
                if (!isPlaying) return
                resetSession()
            }
            if (isPlaying) {
                if (startedAtElapsedMs == null) startedAtElapsedMs = System.currentTimeMillis()
            } else {
                startedAtElapsedMs?.let { accumulatedPlayMs += (System.currentTimeMillis() - it).coerceAtLeast(0L) }
                startedAtElapsedMs = null
            }
            if (!immediateRecorded && (getPlayer().isPlaying || currentPlayedMs() > 0L)) {
                recordHistoryEvent(mediaId, currentPlayedMs())
            }
        }

        private fun recordHistoryEvent(mediaId: String, playedMs: Long) {
            if (isHistoryPaused() || immediateRecorded) return
            immediateRecorded = true
            val meta = getCurrentMetadata()?.takeIf { it.id == mediaId }
            val currentToken = sessionToken
            val deferred = CompletableDeferred<Long?>()
            insertResult = deferred

            scope.launch(Dispatchers.IO) {
                var newEventId: Long? = null
                try {
                    val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as? MusicDatabase
                    if (db != null) {
                        ensureSongInDatabase(db, mediaId, meta)
                        val inserted = db.insert(Event(songId = mediaId, timestamp = LocalDateTime.now(), playTime = playedMs))
                        if (inserted > 0L) {
                            newEventId = inserted
                            YouTube.notifyHistorySynced()
                        }
                    }
                } catch (t: Throwable) {
                    System.err.println("[ArchiveTune/History] Failed to record history for $mediaId: ${t.message}")
                } finally {
                    deferred.complete(newEventId)
                    synchronized(this@DesktopHistoryTracker) {
                        if (sessionToken == currentToken) {
                            if (newEventId != null) eventId = newEventId else immediateRecorded = false
                        }
                    }
                }
                if (newEventId != null) {
                    runCatching { registerRemotePlayback(mediaId) }
                }
            }
        }

        private fun refreshSongMetadata() {
            val mediaId = currentMediaId ?: return
            val meta = getCurrentMetadata()?.takeIf {
                it.id == mediaId && it.title.isNotBlank() && it.title != "Playing..."
            } ?: return
            scope.launch(Dispatchers.IO) {
                val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as? MusicDatabase ?: return@launch
                if (ensureSongInDatabase(db, mediaId, meta)) YouTube.notifyHistorySynced()
            }
        }

        private suspend fun ensureSongInDatabase(db: MusicDatabase, mediaId: String, meta: MediaMetadata?): Boolean {
            val existing = db.getSongById(mediaId)
            val realMeta = meta?.takeIf { it.title.isNotBlank() && it.title != "Playing..." }
            if (realMeta != null && existing != null &&
                (existing.song.title == "Unknown Title" || existing.song.title == "Playing...")
            ) {
                db.update(existing, realMeta)
                return true
            }
            if (existing != null) return false
            val songToInsert = realMeta ?: MediaMetadata(
                id = mediaId,
                title = "Unknown Title",
                artists = meta?.artists?.takeIf { it.isNotEmpty() }
                    ?: listOf(MediaMetadata.Artist(id = null, name = "Unknown Artist")),
                duration = meta?.duration ?: 0,
                thumbnailUrl = meta?.thumbnailUrl ?: "https://i.ytimg.com/vi/$mediaId/hqdefault.jpg",
            )
            try {
                db.insert(songToInsert)
            } catch (t: Throwable) {
                System.err.println("[ArchiveTune/History] Song metadata insert failed for $mediaId: ${t.message}")
                if (db.getSongById(mediaId) == null) db.insert(songToInsert.toSongEntity())
            }
            return true
        }

        @Synchronized
        fun finalizeCurrentSession() {
            val mediaId = currentMediaId ?: return
            if (finalized) return
            finalized = true
            startedAtElapsedMs?.let {
                accumulatedPlayMs += (System.currentTimeMillis() - it).coerceAtLeast(0L)
                startedAtElapsedMs = null
            }

            val totalPlayed = accumulatedPlayMs
            val existingEventId = eventId
            val pendingInsert = insertResult
            val meta = getCurrentMetadata()?.takeIf { it.id == mediaId }
            val thresholdMs = historyThresholdMs()
            if (isHistoryPaused()) return
            if (totalPlayed <= 0L && pendingInsert == null && existingEventId == null) return

            scope.launch(Dispatchers.IO) {
                val insertedId = runCatching { pendingInsert?.await() }.getOrNull()
                try {
                    val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as? MusicDatabase ?: return@launch
                    ensureSongInDatabase(db, mediaId, meta)
                    val targetEventId = existingEventId
                        ?: insertedId?.takeIf { it > 0L }
                        ?: db.insert(Event(songId = mediaId, timestamp = LocalDateTime.now(), playTime = totalPlayed))
                            .takeIf { it > 0L }
                    if (targetEventId != null) {
                        db.updateEventPlayTime(targetEventId, totalPlayed)
                        YouTube.notifyHistorySynced()
                    }
                    if (totalPlayed >= thresholdMs) {
                        db.incrementTotalPlayTime(mediaId, totalPlayed)
                        db.incrementPlayCount(mediaId)
                    }
                } catch (t: Throwable) {
                    System.err.println("[ArchiveTune/History] Failed to finalize history for $mediaId: ${t.message}")
                }
            }
        }

        private suspend fun registerRemotePlayback(mediaId: String) {
            val trackingUrl = YTPlayerUtils.playerResponseForMetadata(mediaId)
                .getOrNull()?.playbackTracking?.videostatsPlaybackUrl?.baseUrl
            if (!trackingUrl.isNullOrBlank()) {
                YouTube.registerPlayback(playlistId = null, playbackTracking = trackingUrl)
                    .onSuccess { YouTube.notifyHistorySynced() }
            }
        }
    }

    val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    val historyTracker = DesktopHistoryTracker(
        scope = serviceScope,
        getPlayer = { desktopPlayerImpl },
        getCurrentMetadata = { currentMediaMetadata.value },
    )

    private val desktopPlayerImpl = DesktopPlayerImpl(this)
    val player: DesktopPlayer get() = desktopPlayerImpl
    val localPlayer: DesktopPlayer get() = desktopPlayerImpl

    val currentMediaMetadata = MutableStateFlow<MediaMetadata?>(null)

    private val _unrecoveredPlaybackFailure = MutableStateFlow<PlaybackFailure?>(null)
    val unrecoveredPlaybackFailure = _unrecoveredPlaybackFailure.asStateFlow()
    val sleepTimer by lazy { SleepTimer(serviceScope, desktopPlayerImpl, this) }

    fun setSleepTimerVolumeFactor(factor: Float) {}

    val activeAudioDevice: StateFlow<ActiveOutputDevice> =
        MutableStateFlow(ActiveOutputDevice(PlayerOutputDevice.Unknown, PlayerOutputDevice.Unknown.defaultName))
    val eqCapabilities: StateFlow<EqCapabilities?> = MutableStateFlow(null)
    val bitPerfectStatus: StateFlow<BitPerfectStatus> =
        MutableStateFlow(BitPerfectStatus(fallback = BitPerfectFallback.UNAVAILABLE))

    fun requestBitPerfectUsbPermission() = Unit
    val togetherSessionState: StateFlow<TogetherSessionState> = MutableStateFlow(TogetherSessionState.Idle)
    val canvasPlaybackUseCase: CanvasPlaybackUseCase by lazy {
        androidx.hilt.navigation.compose._createViewModelInstance(CanvasPlaybackUseCase::class.java) as CanvasPlaybackUseCase
    }

    private val dummyCache: Cache = object : Cache {}
    val playerCache: Cache get() = dummyCache
    val downloadCache: Cache get() = dummyCache

    val infiniteQueueLoading: StateFlow<Boolean> = MutableStateFlow(false)
    val queueRestoreCompleted: StateFlow<Boolean> = MutableStateFlow(true)
    val unrecoveredPlaybackError: StateFlow<PlaybackException?> = MutableStateFlow(null)
    val queueRecommendations: StateFlow<QueueRecommendations> = MutableStateFlow(QueueRecommendations())

    private val _recapAudioMuted = MutableStateFlow(false)
    val recapAudioMuted: StateFlow<Boolean> = _recapAudioMuted

    val recapQueueActive: StateFlow<Boolean> = MutableStateFlow(false)
    val waitingForNetworkConnection: StateFlow<Boolean> = MutableStateFlow(false)

    val queueTitle: String? get() = null
    val applicationContext: Context get() = android.content.DummyContext()
    val contentResolver: ContentResolver get() = ContentResolver()
    val cacheDir: File get() = applicationContext.cacheDir
    val filesDir: File get() = applicationContext.filesDir

    fun getString(resId: Int): String = applicationContext.getString(resId)
    fun getString(resId: Int, vararg formatArgs: Any?): String = applicationContext.getString(resId, *formatArgs)

    @Volatile private var currentQueue: Queue? = null
    private val isLoadingMoreQueue = AtomicBoolean(false)
    private var queueLoadJob: Job? = null

    fun loadMoreQueueItems() {
        val q = currentQueue ?: return
        if (!q.hasNextPage() || !isLoadingMoreQueue.compareAndSet(false, true)) return
        serviceScope.launch(Dispatchers.IO) {
            try {
                val newItems = q.nextPage()
                if (newItems.isNotEmpty() && currentQueue === q) {
                    desktopPlayerImpl.runOnMain {
                        if (currentQueue === q) desktopPlayerImpl.addMediaItems(newItems)
                    }
                }
            } catch (e: CancellationException) {
                throw e
            } catch (t: Throwable) {
                System.err.println("[ArchiveTune/Audio] Error in queue.nextPage(): ${t.message}")
            } finally {
                isLoadingMoreQueue.set(false)
            }
        }
    }

    fun playQueue(vararg args: Any?) {
        val queue = args.firstOrNull() as? Queue ?: return
        queueLoadJob?.cancel()
        queueLoadJob = null
        currentQueue = queue
        val playWhenReady = args.getOrNull(1) as? Boolean ?: true

        if (queue is ListQueue && queue.items.isNotEmpty()) {
            val idx = queue.startIndex.coerceIn(queue.items.indices)
            desktopPlayerImpl.playWhenReady = playWhenReady
            desktopPlayerImpl.setMediaItems(queue.items, idx, queue.position)
            queue.items.getOrNull(idx)?.metadata?.let { currentMediaMetadata.value = it }
            if (playWhenReady) desktopPlayerImpl.play()
            return
        }

        val preload = queue.preloadItem
        val videoId = runCatching {
            val ep = queue.javaClass.getDeclaredField("endpoint").apply { isAccessible = true }.get(queue)
            ep?.javaClass?.getMethod("getVideoId")?.invoke(ep) as? String
        }.getOrNull()

        val initialMeta = preload ?: videoId?.takeIf { it.isNotBlank() }?.let { id ->
            MediaMetadata(
                id = id,
                title = "Playing...",
                artists = emptyList(),
                duration = 0,
                thumbnailUrl = "https://i.ytimg.com/vi/$id/hqdefault.jpg",
            )
        }

        if (initialMeta != null) {
            currentMediaMetadata.value = initialMeta
            desktopPlayerImpl.playWhenReady = playWhenReady
            desktopPlayerImpl.setMediaItems(listOf(initialMeta.toMediaItem()), 0, 0L)
            if (playWhenReady) desktopPlayerImpl.play()
        }

        queueLoadJob = serviceScope.launch(Dispatchers.IO) {
            try {
                val initialStatus = queue.getInitialStatus()
                val items = initialStatus.items
                if (items.isNotEmpty() && isActive && currentQueue === queue) {
                    desktopPlayerImpl.runOnMain {
                        if (currentQueue !== queue) return@runOnMain
                        val index = initialStatus.mediaItemIndex.coerceIn(items.indices)
                        desktopPlayerImpl.playWhenReady = playWhenReady
                        desktopPlayerImpl.setMediaItems(items, index, initialStatus.position)
                        (items.getOrNull(index)?.metadata ?: initialMeta)?.let { currentMediaMetadata.value = it }
                        if (playWhenReady) desktopPlayerImpl.play()
                    }
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Throwable) {
                System.err.println("[ArchiveTune/Audio] Error in queue.getInitialStatus(): ${e.message}")
            }
        }
    }

    private fun extractMediaItems(args: Array<out Any?>): List<MediaItem>? =
        (args.firstOrNull() as? List<*>)?.filterIsInstance<MediaItem>()
            ?: (args.firstOrNull() as? MediaItem)?.let(::listOf)

    fun playNext(vararg args: Any?) {
        val items = extractMediaItems(args) ?: return
        desktopPlayerImpl.addMediaItems(desktopPlayerImpl.currentMediaItemIndex + 1, items)
    }

    fun addToQueue(vararg args: Any?) {
        val items = extractMediaItems(args) ?: return
        desktopPlayerImpl.addMediaItems(items)
    }

    internal fun removeQueueItems(windows: List<Timeline.Window>): QueueRemoval? = null
    internal fun restoreQueueItems(removal: QueueRemoval): Boolean = false
    internal fun discardQueueRemoval(removal: QueueRemoval) {}
    fun refreshQueueRecommendations(force: Boolean = false) {}
    fun selectQueueChip(id: String) {}
    fun clearQueueContinuation() {}

    fun setRecapMuted(muted: Boolean) {
        _recapAudioMuted.value = muted
    }

    fun playRecapQueue(queue: ListQueue): Boolean = false

    fun moveQueueItemToNext(vararg args: Any?) {
        val index = args.firstOrNull() as? Int ?: return
        val currentIdx = desktopPlayerImpl.currentMediaItemIndex
        val count = desktopPlayerImpl.mediaItemCount
        if (index == currentIdx || index !in 0 until count || currentIdx !in 0 until count) return
        val target = if (index < currentIdx) currentIdx else (currentIdx + 1).coerceAtMost(count - 1)
        desktopPlayerImpl.moveMediaItem(index, target)
    }

    fun playFromVoiceSearch(vararg args: Any?) {}

    fun stopAndClearPlayback(clearPersistentState: Boolean = false) {
        queueLoadJob?.cancel()
        queueLoadJob = null
        currentQueue = null
        desktopPlayerImpl.clearMediaItems()
    }

    fun startRadioSeamlessly(vararg args: Any?) {
        val meta = currentMediaMetadata.value ?: return
        playQueue(YouTubeQueue.radio(meta))
    }

    fun onInfiniteQueueEnabled() {}
    fun onInfiniteQueueDisabled() {}

    fun toggleLike() {
        val meta = currentMediaMetadata.value ?: return
        serviceScope.launch(Dispatchers.IO) {
            try {
                val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as? MusicDatabase ?: return@launch
                val existing = db.getSongById(meta.id)
                if (existing != null) {
                    db.update(existing.song.toggleLike())
                } else {
                    db.insert(meta)
                    db.getSongById(meta.id)?.let { db.update(it.song.toggleLike()) }
                }
            } catch (e: Throwable) {
                System.err.println("[ArchiveTune/Audio] toggleLike error: ${e.message}")
            }
        }
    }

    fun refreshActiveDevice() {}

    fun pauseFromSleepTimer() {
        desktopPlayerImpl.pause()
    }

    fun forceDiscordSync(vararg args: Any?) {}
    fun refreshDiscordNow() {}
    fun applySystemEqPreset(vararg args: Any?) {}
    fun applyEqFlatPreset() {}
    fun requestTogetherControl(vararg args: Any?) {}
    fun leaveTogether() {}
    fun transferTogetherHostOwnership(newHostId: String, newHostName: String = "") {}
    fun banTogetherParticipant(participantId: String) {}
    fun unbanTogetherParticipant(participantId: String) {}
    fun updateTogetherSettings(settings: Any?) {}
    fun approveTogetherParticipant(participantId: String, approved: Boolean) {}
    fun kickTogetherParticipant(participantId: String) {}
    fun startTogetherHost(port: Int = 0, displayName: String = "", settings: Any? = null) {}
    fun startTogetherOnlineHost(displayName: String = "", settings: Any? = null) {}
    fun joinTogether(vararg args: Any?) {}
    fun joinTogetherOnline(vararg args: Any?) {}

    companion object {
        const val PERSISTENT_QUEUE_FILE = "persistent_queue.data"

        const val NOTIFICATION_ID = 1001
        const val CHANNEL_ID = "archivetune_playback"
        const val ACTION_MEDIA_NOTIFICATION_DISMISSED =
            "moe.rukamori.archivetune.MEDIA_NOTIFICATION_DISMISSED"
        const val EXTRA_MEDIA_NOTIFICATION_DELETE_INTENT =
            "moe.rukamori.archivetune.EXTRA_MEDIA_NOTIFICATION_DELETE_INTENT"

        const val ROOT = "root"
        const val HOME = "home"
        const val HOME_QUICK_PICKS = "home_quick_picks"
        const val HOME_SUGGESTED_SONGS = "home_suggested_songs"
        const val HOME_KEEP_LISTENING = "home_keep_listening"
        const val HOME_FORGOTTEN_FAVORITES = "home_forgotten_favorites"
        const val HOME_MIXES_AND_RADIOS = "home_mixes_and_radios"
        const val QUICK_PICKS = "quick_picks"
        const val LIBRARY = "library"
        const val PLAYLIST = "playlist"
        const val ONLINE_PLAYLIST = "online_playlist"
        const val ARTIST = "artist"
        const val ALBUM = "album"
        const val SONG = "song"
        const val LIKED = "liked"
        const val DOWNLOADED = "downloaded"
        const val RECENT = "recent"
    }
}
