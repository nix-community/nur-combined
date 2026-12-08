package android.content

import android.net.Uri
import android.os.Bundle

open class Intent {
    constructor()
    constructor(action: String) {
        this.action = action
    }
    constructor(action: String, uri: Uri) {
        this.action = action
        this.data = uri
    }
    constructor(context: Context, cls: Class<*>)
    constructor(intent: Intent) {
        this.action = intent.action
        this.data = intent.data
        this.type = intent.type
        this.flags = intent.flags
        this.clipData = intent.clipData
        this.extras.putAll(intent.extras)
    }

    var clipData: ClipData? = null
    var data: Uri? = null
        private set
    val extras: Bundle = Bundle()
    var action: String? = null
    var type: String? = null
    var flags: Int = 0

    fun getStringExtra(name: String): String? = extras.getString(name)
    fun getIntExtra(name: String, defaultValue: Int): Int = extras.getInt(name, defaultValue)
    fun getBooleanExtra(name: String, defaultValue: Boolean): Boolean = extras.getBoolean(name, defaultValue)
    fun getLongExtra(name: String, defaultValue: Long): Long = extras.getLong(name, defaultValue)
    fun getParcelableExtra(name: String): Any? = extras.getParcelable(name)

    fun putExtra(name: String, value: String?): Intent = apply { extras.putString(name, value) }
    fun putExtra(name: String, value: Int): Intent = apply { extras.putInt(name, value) }
    fun putExtra(name: String, value: Boolean): Intent = apply { extras.putBoolean(name, value) }
    fun putExtra(name: String, value: Long): Intent = apply { extras.putLong(name, value) }
    fun putExtra(name: String, value: Bundle?): Intent = apply { if (value != null) extras.putAll(value) }
    fun putExtra(name: String, value: Any?): Intent = apply { extras.putParcelable(name, value) }

    fun setAction(action: String): Intent = apply { this.action = action }
    fun addFlags(flags: Int): Intent = apply { this.flags = this.flags or flags }
    fun setData(uri: Uri): Intent = apply { this.data = uri }
    fun setPackage(pkg: String): Intent = this
    fun setClass(context: Context, cls: Class<*>): Intent = this
    fun setType(type: String): Intent = apply { this.type = type }
    fun setClassName(packageName: String, className: String): Intent = this
    fun setClassName(context: Context, className: String): Intent = this
    fun addCategory(category: String): Intent = this
    fun setDataAndType(data: Uri, type: String): Intent = apply { this.data = data; this.type = type }
    val dataString: String? get() = data?.toString()
    fun resolveActivity(packageManager: android.content.pm.PackageManager?): ComponentName? = null

    companion object {
        fun createChooser(target: Intent, title: CharSequence?): Intent = Intent(target)
        fun parseUri(uriString: String, flags: Int): Intent? = Intent(ACTION_VIEW, Uri.parse(uriString))

        const val URI_INTENT_SCHEME = 1
        const val EXTRA_TEXT = "android.intent.extra.TEXT"
        const val EXTRA_STREAM = "android.intent.extra.STREAM"
        const val ACTION_CHANNEL_NOTIFICATION_SETTINGS = "android.settings.CHANNEL_NOTIFICATION_SETTINGS"
        const val EXTRA_CHANNEL_ID = "android.provider.extra.CHANNEL_ID"
        const val EXTRA_APP_PACKAGE = "android.provider.extra.APP_PACKAGE"
        const val ACTION_MAIN = "android.intent.action.MAIN"
        const val ACTION_VIEW = "android.intent.action.VIEW"
        const val ACTION_SEND = "android.intent.action.SEND"
        const val ACTION_PICK = "android.intent.action.PICK"
        const val ACTION_GET_CONTENT = "android.intent.action.GET_CONTENT"
        const val ACTION_WEB_SEARCH = "android.intent.action.WEB_SEARCH"
        const val ACTION_DIAL = "android.intent.action.DIAL"
        const val ACTION_SENDTO = "android.intent.action.SENDTO"
        const val ACTION_SEARCH = "android.intent.action.SEARCH"
        const val EXTRA_QUERY = "android.intent.extra.QUERY"
        const val CATEGORY_LAUNCHER = "android.intent.category.LAUNCHER"
        const val CATEGORY_BROWSABLE = "android.intent.category.BROWSABLE"
        const val FLAG_ACTIVITY_CLEAR_TASK = 32768
        const val FLAG_ACTIVITY_NEW_TASK = 0x10000000
        const val FLAG_ACTIVITY_SINGLE_TOP = 0x20000000
        const val FLAG_ACTIVITY_CLEAR_TOP = 0x04000000
        const val FLAG_GRANT_READ_URI_PERMISSION = 0x00000001
        const val FLAG_GRANT_WRITE_URI_PERMISSION = 0x00000002
        const val FLAG_IMMUTABLE = 0x04000000
        const val FLAG_UPDATE_CURRENT = 0x08000000
        const val ACTION_BATTERY_CHANGED = "android.intent.action.BATTERY_CHANGED"
        const val ACTION_SCREEN_OFF = "android.intent.action.SCREEN_OFF"
        const val ACTION_TIMEZONE_CHANGED = "android.intent.action.TIMEZONE_CHANGED"
        const val ACTION_TIME_CHANGED = "android.intent.action.TIME_SET"
        const val ACTION_TIME_TICK = "android.intent.action.TIME_TICK"
        const val ACTION_SEND_MULTIPLE = "android.intent.action.SEND_MULTIPLE"
    }
}
