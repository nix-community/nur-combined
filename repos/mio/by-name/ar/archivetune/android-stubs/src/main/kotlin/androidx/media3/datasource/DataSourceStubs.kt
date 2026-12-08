package androidx.media3.datasource

import android.net.Uri

/* media3's in-memory DataSource, used by modules that serve an inline manifest. */
open class ByteArrayDataSource(private val data: ByteArray) : DataSource {
    private var position = 0
    private var opened = false

    override fun addTransferListener(transferListener: TransferListener) {}

    override fun open(dataSpec: DataSpec): Long {
        position = 0
        opened = true
        return data.size.toLong()
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (!opened) return -1
        if (position >= data.size) return -1
        val count = minOf(length, data.size - position)
        System.arraycopy(data, position, buffer, offset, count)
        position += count
        return count
    }

    override fun getUri(): Uri? = null

    override fun close() {
        opened = false
    }

    override fun getResponseHeaders(): Map<String, List<String>> = emptyMap()
}

open class DataSpec {
    val length: Long = 0L
    val position: Long = 0L
    val uri: android.net.Uri? = null
    val key: String? = null
    val absoluteStreamPosition: Long = 0L
    val httpRequestHeaders: Map<String, String> = emptyMap()

    open fun subrange(offset: Long, length: Long): DataSpec = this

    open fun subrange(offset: Long): DataSpec = this

    fun buildUpon(): Builder = Builder(this)

    class Builder(origin: DataSpec? = null) {
        private var uri: android.net.Uri? = origin?.uri
        private var headers: Map<String, String> = origin?.httpRequestHeaders ?: emptyMap()

        fun setUri(uri: android.net.Uri): Builder = apply { this.uri = uri }

        fun setUri(uri: String): Builder = apply { this.uri = android.net.Uri.parse(uri) }

        fun setHttpRequestHeaders(headers: Map<String, String>): Builder = apply { this.headers = headers }

        fun build(): DataSpec = DataSpec()
    }

    companion object { }
}

open class DefaultDataSource {
    class Factory(
        val context: Any = Any(),
        val baseDataSourceFactory: Any = Any(),
    )

    companion object { }
}

/*
 * media3's HttpDataSource with its nested exception type. Upstream inspects
 * `InvalidResponseCodeException.responseCode` when reporting playback errors.
 */
open class HttpDataSource {
    open class HttpDataSourceException(
        message: String? = null,
        val dataSpec: DataSpec? = null,
        val type: Int = 0,
    ) : Exception(message)

    open class InvalidResponseCodeException(
        val responseCode: Int = 0,
        val responseMessage: String? = null,
        val headerFields: Map<String, List<String>> = emptyMap(),
        dataSpec: DataSpec? = null,
    ) : HttpDataSourceException("Invalid response code $responseCode", dataSpec)

    companion object { }
}

open class ResolvingDataSource {
    class Factory(upstream: Any, resolver: Any)
    companion object { }
}

open class TransferListener {
    companion object { }
}
