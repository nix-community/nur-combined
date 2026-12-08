package android.content.res

import java.io.ByteArrayInputStream
import java.io.FileDescriptor
import java.io.InputStream

open class AssetFileDescriptor {
    val fileDescriptor: FileDescriptor = FileDescriptor()

    val startOffset: Long = 0L

    val length: Long = 0L

    val declaredLength: Long = 0L

    fun createInputStream(): java.io.FileInputStream? = null

    fun createOutputStream(): java.io.FileOutputStream? = null

    fun close() {}
}

open class AssetManager {
    open fun open(fileName: String): InputStream = ByteArrayInputStream(ByteArray(0))
}

open class Configuration {
    constructor()
    constructor(config: Configuration)
    
    @JvmField var screenWidthDp: Int = 0
    @JvmField var screenHeightDp: Int = 0
    @JvmField var densityDpi: Int = 0
    @JvmField var fontScale: Float = 1f
    @JvmField var orientation: Int = ORIENTATION_PORTRAIT
    @JvmField var smallestScreenWidthDp: Int = 0
    @JvmField var locales: android.os.LocaleList = android.os.LocaleList.getDefault()
    @JvmField var uiMode: Int = 0
    
    open fun setLocale(locale: java.util.Locale) {}
    
    companion object {
        const val ORIENTATION_PORTRAIT = 1
        const val ORIENTATION_LANDSCAPE = 2
        const val ORIENTATION_UNDEFINED = 0
        const val UI_MODE_TYPE_MASK = 0x0f
        const val UI_MODE_TYPE_TELEVISION = 0x04
    }
}

open class Resources {
    open fun getIdentifier(name: String, defType: String, defPackage: String): Int = 0
    open fun getStringArray(id: Int): Array<String> = emptyArray()
    open fun getQuantityString(id: Int, quantity: Int): String = ""
    open fun getQuantityString(id: Int, quantity: Int, vararg formatArgs: Any): String = ""
    open fun openRawResource(id: Int): java.io.InputStream = java.io.ByteArrayInputStream(ByteArray(0))
    open fun getInteger(id: Int): Int = 0
    open fun getDimensionPixelSize(id: Int): Int = 0
    open class Theme {
        open fun obtainStyledAttributes(attrs: IntArray): Any = Any()
    }
    open val configuration: Configuration = Configuration()
    open val displayMetrics: android.util.DisplayMetrics = android.util.DisplayMetrics()
    open fun updateConfiguration(config: Configuration, metrics: android.util.DisplayMetrics) {}
}
