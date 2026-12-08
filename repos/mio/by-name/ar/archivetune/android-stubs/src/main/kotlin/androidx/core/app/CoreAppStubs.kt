package androidx.core.app

import android.app.Activity
import android.app.Notification
import android.content.Context

object ActivityCompat {
    @JvmStatic
    fun shouldShowRequestPermissionRationale(activity: Activity?, permission: String): Boolean = false
}

open class NotificationCompat {
    open class Builder(context: Context, channelId: String) {
        open fun setSmallIcon(icon: Int): Builder = this
        open fun setContentTitle(title: CharSequence): Builder = this
        open fun setContentText(text: CharSequence): Builder = this
        open fun setPriority(pri: Int): Builder = this
        open fun setContentIntent(intent: android.app.PendingIntent): Builder = this
        open fun setAutoCancel(autoCancel: Boolean): Builder = this
        open fun addAction(icon: Int, title: CharSequence, intent: android.app.PendingIntent): Builder = this
        open fun build(): Notification = Notification()
    }
    companion object {
        const val PRIORITY_DEFAULT = 0
    }
}

open class NotificationManagerCompat {
    companion object {
        fun from(context: Context): NotificationManagerCompat = NotificationManagerCompat()
    }
    open fun cancel(id: Int) {}
    open fun notify(id: Int, notification: android.app.Notification) {}
    open fun createNotificationChannel(channel: android.app.NotificationChannel) {}
    open fun areNotificationsEnabled(): Boolean = true
    open fun getNotificationChannel(channelId: String): android.app.NotificationChannel? = null
}
