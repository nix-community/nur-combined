package androidx.media3.datasource.cache

import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.TransferListener

open class CacheDataSink {
    companion object { }
}

open class CacheDataSource {
    class Factory : DataSource.Factory {
        fun setCache(cache: Any?): Factory = this
        fun setUpstreamDataSourceFactory(factory: Any?): Factory = this
        fun setCacheWriteDataSinkFactory(factory: Any?): Factory = this
        fun setCacheKeyFactory(factory: Any?): Factory = this
        fun setFlags(flags: Int): Factory = this
        override fun createDataSource(): DataSource = EmptyDataSource
    }
    companion object {
        const val FLAG_IGNORE_CACHE_ON_ERROR = 1
    }
}

private object EmptyDataSource : DataSource {
    override fun addTransferListener(transferListener: TransferListener) {}
    override fun open(dataSpec: DataSpec): Long = 0L
    override fun read(buffer: ByteArray, offset: Int, length: Int): Int = -1
    override fun getUri(): android.net.Uri? = null
    override fun close() {}
    override fun getResponseHeaders(): Map<String, List<String>> = emptyMap()
}

/* media3's per-request cache key hook. */
fun interface CacheKeyFactory {
    fun getKey(dataSpec: DataSpec): String
}

class CacheSpan : Comparable<CacheSpan> {
    val lastTouchTimestamp: Long = 0L
    val length: Long = 0L
    override fun compareTo(other: CacheSpan): Int = 0
}

/*
 * media3's ContentMetadata. Upstream reads values out of it via
 * getContentMetadata(key).get(ContentMetadata.KEY_CONTENT_LENGTH, -1L).
 */
open class ContentMetadata {
    fun get(key: String, defaultValue: Long): Long = defaultValue

    fun get(key: String, defaultValue: String?): String? = defaultValue

    fun get(key: String, defaultValue: ByteArray?): ByteArray? = defaultValue

    fun contains(key: String): Boolean = false

    companion object {
        const val KEY_CONTENT_LENGTH: String = "exo_len"

        @JvmStatic
        fun getContentMetadataKey(key: String): String? = null

        @JvmStatic
        fun getContentLength(metadata: ContentMetadata): Long =
            metadata.get(KEY_CONTENT_LENGTH, -1L)
    }
}

open class ContentMetadataMutations {
    companion object { }
}

open class LeastRecentlyUsedCacheEvictor(
    val maxBytes: Long = 0L,
) {
    companion object { }
}

open class NoOpCacheEvictor {
    companion object { }
}

/*
 * Upstream constructs SimpleCache(file, evictor, databaseProvider) and treats it as a
 * Cache, so it must extend the Cache fake. Nothing is cached on the desktop port.
 */
open class SimpleCache(
    val file: java.io.File? = null,
    val evictor: Any? = null,
    val databaseProvider: Any? = null,
    val flags: Int = 0,
) : Cache {
    companion object { }
}
