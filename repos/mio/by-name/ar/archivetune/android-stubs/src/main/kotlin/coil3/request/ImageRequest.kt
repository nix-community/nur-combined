package coil3.request

import coil3.Image
import coil3.size.Size

/* Coil's cache policy; upstream reads `networkCachePolicy.readEnabled` in an interceptor. */
class CachePolicy(
    val readEnabled: Boolean = true,
    val writeEnabled: Boolean = true,
) {
    companion object {
        val ENABLED = CachePolicy()
        val DISABLED = CachePolicy(readEnabled = false, writeEnabled = false)
        val READ_ONLY = CachePolicy(writeEnabled = false)
        val WRITE_ONLY = CachePolicy(readEnabled = false)
    }
}

open class ErrorResult(
    override val image: Image?,
    open val request: ImageRequest,
    open val throwable: Throwable
) : ImageResult()

/*
 * Coil 3's request model. The real coil3 JVM artifact cannot be used here: upstream
 * targets Android and uses Android-only coil3 APIs (allowHardware,
 * LocalPlatformContext.imageLoader), which the JVM publication does not ship. The
 * port keeps the builder chain the app calls, loosely typed.
 */
class ImageRequest(val data: Any? = null) {
    /* Upstream reads these off a request in its OkHttp interceptor. */
    val networkCachePolicy: CachePolicy = CachePolicy()

    val memoryCachePolicy: CachePolicy = CachePolicy()

    val diskCachePolicy: CachePolicy = CachePolicy()

    fun newBuilder(): Builder = Builder(data)

    class Builder(var data: Any? = null) {
        fun data(data: Any?): Builder {
            this.data = data
            return this
        }

        fun size(size: Size): Builder = this
        fun size(size: Int): Builder = this

        fun size(width: Int, height: Int): Builder = this

        fun allowHardware(enable: Boolean): Builder = this

        fun allowRgb565(enable: Boolean): Builder = this

        fun crossfade(enable: Boolean): Builder = this

        fun crossfade(durationMillis: Int): Builder = this

        fun memoryCachePolicy(policy: Any): Builder = this

        fun diskCachePolicy(policy: Any): Builder = this

        fun networkCachePolicy(policy: Any): Builder = this

        fun memoryCacheKey(key: String?): Builder = this

        fun diskCacheKey(key: String?): Builder = this

        fun placeholder(painter: Any?): Builder = this

        fun error(painter: Any?): Builder = this

        fun fallback(painter: Any?): Builder = this

        fun listener(listener: Any?): Builder = this

        fun transformations(vararg transformations: Any): Builder = this

        fun build(): ImageRequest = ImageRequest(data)

        companion object {
            fun from(context: Any): Builder = Builder()
        }
    }

    companion object {
        val DEFAULT = ImageRequest()
    }
}

sealed class ImageResult {
    open val image: Image? = null
}

open class SuccessResult(
    override val image: Image,
    open val request: ImageRequest
) : ImageResult()

fun Any.allowHardware(enable: Boolean): Any = this

fun Any.crossfade(enable: Boolean): Any = this
