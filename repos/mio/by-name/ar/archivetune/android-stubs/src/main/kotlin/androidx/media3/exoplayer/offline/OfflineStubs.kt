package androidx.media3.exoplayer.offline

open class DefaultDownloadIndex {
    companion object { }
}

open class DefaultDownloaderFactory(
    cacheDataSourceFactory: androidx.media3.datasource.cache.CacheDataSource.Factory,
    executor: java.util.concurrent.Executor,
) : DownloaderFactory()

open class Download(
    val request: DownloadRequest = DownloadRequest("", android.net.Uri.EMPTY),
    val state: Int = 0,
    val startTimeMs: Long = 0L,
    val updateTimeMs: Long = 0L,
    val contentLength: Long = 0L,
    val stopReason: Int = 0,
    val failureReason: Int = 0,
    val bytesDownloaded: Long = 0L,
    @get:JvmName("percentDownloadedValue") val percentDownloaded: Float = 0f,
) {
    /*
     * Upstream calls the Java-style getter `download.getPercentDownloaded()` while the rest of
     * the app reads the property; both would produce the same JVM signature, so the property's
     * getter is renamed instead.
     */
    fun getPercentDownloaded(): Float = percentDownloaded

    @Target(
        AnnotationTarget.VALUE_PARAMETER,
        AnnotationTarget.FIELD,
        AnnotationTarget.PROPERTY,
        AnnotationTarget.FUNCTION,
    )
    @Retention(AnnotationRetention.RUNTIME)
    annotation class State

    companion object {
        const val STATE_QUEUED = 0
        const val STATE_STOPPED = 1
        const val STATE_DOWNLOADING = 2
        const val STATE_COMPLETED = 3
        const val STATE_FAILED = 4
        const val STATE_REMOVING = 5
        const val STATE_RESTARTING = 7
        const val STOP_REASON_NONE = 0
        const val FAILURE_REASON_NONE = 0
    }
}

open class DownloadManager {
    /* ExoDownloadService implements this to react to download state changes. */
    interface Listener {
        fun onInitialized(downloadManager: DownloadManager) {}

        fun onDownloadChanged(
            downloadManager: DownloadManager,
            download: Download,
            finalException: Exception?,
        ) {}

        fun onDownloadRemoved(downloadManager: DownloadManager, download: Download) {}

        fun onIdle(downloadManager: DownloadManager) {}
    }

    /* Upstream iterates the active downloads (ExoDownloadService). */
    val currentDownloads: List<Download> = emptyList()

    fun removeAllDownloads() {}

    fun getDownload(id: String): Download? = null

    fun getDownloads(): List<Download> = emptyList()

    fun addDownload(request: DownloadRequest): Int = 0

    fun removeDownload(id: String) {}

    fun resumeDownloads() {}

    fun pauseDownloads() {}

    fun getDownloadIndex(): Any = Any()

    companion object { }
}

/* Upstream builds the failure notification through this helper. */
open class DownloadNotificationHelper(
    context: Any? = null,
    channelId: String? = null,
    channelNameResourceId: Int = 0,
) {
    open fun buildDownloadFailedNotification(
        context: Any?,
        smallIconResourceId: Int,
        download: Download?,
        errorMessage: String?,
    ): Any = Any()

    open fun buildProgressNotification(
        context: Any?,
        download: Download,
        notMetRequirements: Int,
    ): Any = Any()

    open fun buildDownloadCompletedNotification(
        context: Any?,
        download: Download,
    ): Any = Any()
}

open class DownloadProgress {
    companion object { }
}

open class DownloadRequest(val id: String, val uri: android.net.Uri) {
    val mimeType: String? = null
    val keySetId: ByteArray? = null
    val customCacheKey: String? = null
    val data: ByteArray = ByteArray(0)
    val streamKeys: List<Any> = emptyList()

    class Builder(val id: String, val uri: android.net.Uri) {
        fun setCustomCacheKey(customCacheKey: String?) = this
        fun setMimeType(mimeType: String?) = this
        fun setData(data: ByteArray?) = this
        fun build() = DownloadRequest(id, uri)
    }
}

open class DownloadService(
    val foregroundNotificationId: Int = 0,
    val foregroundNotificationUpdateInterval: Long = 0,
    val channelId: String? = null,
    val channelNameResourceId: Int = 0,
    val channelDescriptionResourceId: Int = 0
) : android.app.Service() {
    /* Subclasses provide these; the port's DownloadService must expose them as overridable. */
    open fun getDownloadManager(): androidx.media3.exoplayer.offline.DownloadManager =
        throw NotImplementedError()

    open fun getScheduler(): androidx.media3.exoplayer.scheduler.Scheduler? = null

    open fun getForegroundNotification(
        downloads: MutableList<Download>,
        notMetRequirements: Int,
    ): Any = Any()

    open fun onDownloadChanged(
        downloadManager: Any?,
        download: Download,
        finalState: Any?,
    ) {}

    open fun onDownloadRemoved(downloadManager: Any?, download: Download) {}

    companion object {
        @JvmStatic fun sendRemoveDownload(context: android.content.Context, clazz: Class<out DownloadService>, id: String, foreground: Boolean) {}
        @JvmStatic fun sendAddDownload(context: android.content.Context, clazz: Class<out DownloadService>, downloadRequest: DownloadRequest, stopReason: Int, foreground: Boolean) {}

        @JvmStatic fun sendAddDownload(context: android.content.Context, clazz: Class<out DownloadService>, downloadRequest: DownloadRequest, foreground: Boolean) {}
        @JvmStatic fun sendSetStopReason(context: android.content.Context, clazz: Class<out DownloadService>, id: String, stopReason: Int, foreground: Boolean) {}
        @JvmStatic fun sendRemoveAllDownloads(context: android.content.Context, clazz: Class<out DownloadService>, foreground: Boolean) {}
    }
}

/*
 * media3's Downloader is an interface (ResumingDownloader implements it as `) : Downloader {`),
 * and the app reaches `factory.createDownloader(request)` plus Downloader.ProgressListener.
 */
interface Downloader {
    fun download(progressListener: ProgressListener?)

    fun cancel()

    fun remove()

    fun getProgress(): DownloadProgress = DownloadProgress()

    interface ProgressListener {
        /* media3 reports progress both as a struct and as three positional values. */
        fun onProgress(progress: DownloadProgress) {}

        fun onProgress(
            contentLength: Long,
            bytesDownloaded: Long,
            percentDownloaded: Float,
        ) {}

        fun onInitialized(request: DownloadRequest) {}
    }

    interface Factory {
        fun createDownloader(request: DownloadRequest): Downloader
    }
}

/* media3's factory for creating downloaders from a request. */
open class DownloaderFactory : Downloader.Factory {
    override fun createDownloader(request: DownloadRequest): Downloader = object : Downloader {
        override fun download(progressListener: Downloader.ProgressListener?) {}
        override fun cancel() {}
        override fun remove() {}
        override fun getProgress(): DownloadProgress = DownloadProgress()
    }

    companion object { }
}
