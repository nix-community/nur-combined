package androidx.core.content

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import java.io.File

fun contentValuesOf(vararg pairs: Pair<String, Any?>): ContentValues = ContentValues()

inline fun <reified T> Context.getSystemService(): T? = null

object ContextCompat {
    @JvmStatic
    fun startForegroundService(context: Context, intent: Intent) {}
    
    @JvmStatic
    fun getSystemService(context: Context, serviceClass: Class<*>): Any? = null
    
    @JvmStatic
    fun checkSelfPermission(context: Context, permission: String): Int = 0
}

open class FileProvider {
    companion object {
        fun getUriForFile(context: Context, authority: String, file: File): Uri = Uri()
    }
}
