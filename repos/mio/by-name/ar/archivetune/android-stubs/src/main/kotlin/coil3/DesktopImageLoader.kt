package coil3

import android.graphics.Bitmap
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.toComposeImageBitmap
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.net.URI
import java.security.MessageDigest
import java.util.Collections
import java.util.LinkedHashMap
import java.util.concurrent.TimeUnit
import javax.imageio.ImageIO

object DesktopImageLoader {
    private val client by lazy {
        OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .followRedirects(true)
            .followSslRedirects(true)
            .build()
    }

    private const val MAX_MEMORY_CACHE_ENTRIES = 300

    private val memoryCache: MutableMap<String, LoadedImage> =
        Collections.synchronizedMap(
            object : LinkedHashMap<String, LoadedImage>(MAX_MEMORY_CACHE_ENTRIES, 0.75f, true) {
                override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, LoadedImage>?): Boolean =
                    size > MAX_MEMORY_CACHE_ENTRIES
            },
        )

    private val diskCacheDir by lazy {
        File(android.content.DesktopStoragePaths.cacheDir, "images").apply { mkdirs() }
    }

    data class LoadedImage(
        val imageBitmap: ImageBitmap,
        val bitmap: Bitmap?,
    )

    fun resolveModel(model: Any?): Any? = when (model) {
        null -> null
        is coil3.request.ImageRequest -> model.data
        is android.net.Uri, is coil3.Uri, is URI, is java.net.URL -> model.toString()
        else -> model
    }

    fun getCacheKey(data: Any?): String? = when (data) {
        is String -> data
        is File -> data.absolutePath
        is ByteArray -> "bytes_${data.contentHashCode()}_${data.size}"
        else -> data?.toString()
    }

    fun getMemoryCached(key: String?): LoadedImage? = key?.let { memoryCache[it] }

    private fun hashUrl(url: String): String = runCatching {
        MessageDigest.getInstance("SHA-256")
            .digest(url.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
    }.getOrElse { url.hashCode().toString() }

    private fun readLocalFile(file: File): ByteArray? =
        runCatching { if (file.isFile) file.readBytes() else null }.getOrNull()

    fun fetchBytes(data: Any?): ByteArray? = when (val resolved = resolveModel(data)) {
        null -> null
        is ByteArray -> resolved
        is File -> readLocalFile(resolved)
        is String -> when {
            resolved.startsWith("http://", ignoreCase = true) || resolved.startsWith("https://", ignoreCase = true) ->
                fetchHttpBytes(resolved)
            resolved.startsWith("file://", ignoreCase = true) ->
                runCatching { readLocalFile(File(URI(resolved))) }
                    .getOrElse { readLocalFile(File(resolved.removePrefix("file://"))) }
            resolved.startsWith("/") -> readLocalFile(File(resolved))
            else -> null
        }
        else -> null
    }

    private fun fetchHttpBytes(url: String): ByteArray? {
        val hash = hashUrl(url)
        val cachedFile = File(diskCacheDir, hash)
        if (cachedFile.isFile && cachedFile.length() > 0) {
            runCatching { return cachedFile.readBytes() }
        }
        return runCatching {
            val request = Request.Builder()
                .url(url)
                .header(
                    "User-Agent",
                    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
                )
                .build()
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) return@use null
                val bytes = response.body.bytes()
                if (bytes.isEmpty()) return@use null
                runCatching {
                    val tmpFile = File.createTempFile("$hash.", ".tmp", diskCacheDir)
                    tmpFile.writeBytes(bytes)
                    if (!tmpFile.renameTo(cachedFile)) tmpFile.delete()
                }
                bytes
            }
        }.getOrNull()
    }

    fun decodeLoadedImage(bytes: ByteArray): LoadedImage? {
        if (bytes.isEmpty()) return null
        // Try native Skia decoding first; defer AWT BufferedImage decoding until pixel access needs it.
        runCatching {
            org.jetbrains.skia.Image.makeFromEncoded(bytes).let { skiaImg ->
                val composeBitmap = skiaImg.toComposeImageBitmap()
                return LoadedImage(
                    imageBitmap = composeBitmap,
                    bitmap = Bitmap(imageBitmap = composeBitmap, encodedBytes = bytes),
                )
            }
        }
        return runCatching {
            val bufferedImage = ImageIO.read(bytes.inputStream()) ?: return null
            val composeBitmap = bufferedImage.toComposeImageBitmap()
            LoadedImage(
                imageBitmap = composeBitmap,
                bitmap = Bitmap(bufferedImage = bufferedImage, imageBitmap = composeBitmap),
            )
        }.getOrNull()
    }

    fun load(data: Any?): LoadedImage? {
        val key = getCacheKey(data)
        if (key != null) memoryCache[key]?.let { return it }
        val bytes = fetchBytes(data) ?: return null
        val decoded = decodeLoadedImage(bytes) ?: return null
        if (key != null) memoryCache[key] = decoded
        return decoded
    }
}
