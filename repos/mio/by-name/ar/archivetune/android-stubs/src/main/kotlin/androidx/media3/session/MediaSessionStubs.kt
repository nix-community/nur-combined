package androidx.media3.session

import android.content.Context
import android.os.Bundle
import androidx.media3.common.MediaItem
import com.google.common.collect.ImmutableList

open class CommandButton {
    companion object { }
}

/*
 * Upstream constructs this as
 * DefaultMediaNotificationProvider(context, { NOTIFICATION_ID }, CHANNEL_ID, R.string.music_player)
 * and then calls setSmallIcon(...), so the constructor and that setter must exist.
 */
open class DefaultMediaNotificationProvider(
    val context: Context? = null,
    val notificationIdProvider: () -> Int = { 0 },
    val channelId: String = "",
    val channelNameResourceId: Int = 0,
    val channelDescriptionResourceId: Int = 0,
) {
    open fun setSmallIcon(smallIconResourceId: Int) {}

    open fun setChannelNameResourceId(channelNameResourceId: Int) {}

    open fun setChannelDescriptionResourceId(channelDescriptionResourceId: Int) {}

    open fun setNotificationIdProvider(provider: () -> Int) {}

    open fun handleCustomCommand(
        session: MediaSession,
        action: String,
        extras: android.os.Bundle,
    ): Boolean = false

    open val notificationChannelInfo: MediaNotification.Provider.NotificationChannelInfo
        get() = MediaNotification.Provider.NotificationChannelInfo()

    open fun createNotification(
        mediaSession: MediaSession,
        mediaButtonPreferences: ImmutableList<CommandButton>,
        actionFactory: MediaNotification.ActionFactory,
        onNotificationChangedCallback: MediaNotification.Provider.Callback,
    ): MediaNotification = MediaNotification()

    companion object { }
}

open class LibraryResult<T> {
    companion object {
        fun <T> ofItem(item: T, params: Any?): LibraryResult<T> = LibraryResult()
        fun <T> ofItemList(items: List<T>, params: Any?): LibraryResult<List<T>> = LibraryResult()
        fun <T> ofError(errorCode: Int): LibraryResult<T> = LibraryResult()
        
        const val RESULT_ERROR_NOT_SUPPORTED = -1
        const val RESULT_ERROR_BAD_VALUE = -2
    }
}

open class MediaLibraryService : android.app.Service() {
    companion object { }
}

/*
 * Upstream implements MediaNotification.Provider (ArchiveTuneMediaNotificationProvider) and
 * overrides handleCustomCommand / getNotificationChannelInfo, so Provider must declare both, and
 * its Callback/NotificationChannelInfo are referenced as MediaNotification.Provider.*.
 */
open class MediaNotification {
    /* Upstream rewrites the delete intent on the underlying Android notification. */
    open val notification: android.app.Notification = android.app.Notification()

    open val notificationId: Int = 0

    interface Provider {
        fun createNotification(
            mediaSession: MediaSession,
            mediaButtonPreferences: ImmutableList<CommandButton>,
            actionFactory: ActionFactory,
            onNotificationChangedCallback: Callback,
        ): MediaNotification = MediaNotification()

        fun handleCustomCommand(
            session: MediaSession,
            action: String,
            extras: android.os.Bundle,
        ): Boolean = false

        fun getNotificationChannelInfo(): NotificationChannelInfo = NotificationChannelInfo()

        fun onUpdateNotification(
            session: MediaSession,
            startInForegroundRequired: Boolean,
        ) {}

        fun onNotificationCancelled(notificationId: Int, dismissedByUser: Boolean) {}

        /** Referred to as MediaNotification.Provider.Callback. */
        fun interface Callback {
            fun onNotificationChanged(notification: MediaNotification)
        }

        /** Referred to as MediaNotification.Provider.NotificationChannelInfo. */
        class NotificationChannelInfo(
            val channelId: String = "",
            val channelNameResourceId: Int = 0,
            val channelDescriptionResourceId: Int = 0,
        )
    }

    fun interface ActionFactory {
        fun createMediaAction(
            mediaSession: MediaSession,
            button: CommandButton,
        ): Any
    }

    companion object { }
}

open class MediaSession {
    class MediaItemsWithStartPosition(
        val mediaItems: List<MediaItem>,
        val startIndex: Int,
        val startPositionMs: Long
    )
    
    companion object { }
}

class SessionCommand(val action: String, val extras: Bundle)

open class SessionError {
    companion object { }
}

open class SessionResult {
    companion object { }
}
