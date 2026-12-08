package moe.rukamori.archivetune.ui.theme

import android.content.Context
import android.net.Uri
import androidx.compose.ui.text.font.FontFamily

object CustomFontLoader {
    val supportedMimeTypes =
        arrayOf(
            "font/ttf",
            "application/x-font-ttf",
            "application/x-font-truetype",
            "application/octet-stream",
        )

    fun displayName(context: Context, uri: Uri): String = ""

    fun isSupportedTtf(context: Context, uri: Uri): Boolean = false

    suspend fun loadFontFamily(context: Context, uriString: String): FontFamily? = FontFamily.Default
}
