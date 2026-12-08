package androidx.media3.common.util

import android.graphics.Bitmap
import android.net.Uri
import com.google.common.util.concurrent.ListenableFuture

interface BitmapLoader {
    fun decodeBitmap(data: ByteArray): ListenableFuture<Bitmap>
    fun loadBitmap(uri: Uri): ListenableFuture<Bitmap>
    fun supportsMimeType(mimeType: String): Boolean = true
}

/* media3's NotificationUtil; upstream posts notifications through setNotification. */
open class NotificationUtil {
    companion object {
        @JvmStatic
        fun setNotification(
            context: Any?,
            notificationId: Int,
            notification: Any?,
        ) {}

        @JvmStatic
        fun setNotification(
            context: Any?,
            notificationId: Int,
            notification: Any?,
            foregroundServiceNotificationId: Int,
        ) {}

        @JvmStatic
        fun createNotificationChannel(context: Any?, channelId: String?, channelName: Int) {}

        @JvmStatic
        fun createNotificationChannel(
            context: Any?,
            channelId: String?,
            channelName: Int,
            channelDescriptionId: Int,
        ) {}

        @JvmStatic
        fun getNotificationChannelId(context: Any?): String? = null
    }
}

@RequiresOptIn
annotation class UnstableApi

/* media3's Util helpers; upstream decodes download request data with fromUtf8Bytes. */
object Util {
    @JvmStatic
    fun fromUtf8Bytes(bytes: ByteArray): String = String(bytes, Charsets.UTF_8)

    @JvmStatic
    fun getUtf8Bytes(value: String): ByteArray = value.toByteArray(Charsets.UTF_8)

    @JvmStatic
    fun getBytesFromHexString(hexString: String): ByteArray = ByteArray(0)

    @JvmStatic
    fun getHexString(bytes: ByteArray): String = ""

    @JvmStatic
    fun inferContentType(uri: android.net.Uri?): Int = 0

    @JvmStatic
    fun toByteArray(inputStream: java.io.InputStream): ByteArray = ByteArray(0)

    @JvmStatic
    fun getStringForTime(formatter: Any?, timeMs: Long): String = ""
}
