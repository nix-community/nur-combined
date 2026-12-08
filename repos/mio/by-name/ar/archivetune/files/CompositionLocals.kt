package moe.rukamori.archivetune

import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.staticCompositionLocalOf
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import moe.rukamori.archivetune.db.MusicDatabase
import moe.rukamori.archivetune.playback.DownloadUtil
import moe.rukamori.archivetune.playback.MusicService
import moe.rukamori.archivetune.playback.PlayerConnection
import moe.rukamori.archivetune.utils.SyncUtils

private val playerConnectionInstance: PlayerConnection by lazy {
    val context = android.content.DummyContext()
    val service = MusicService()
    val binder = MusicService.MusicBinder(service)
    val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as MusicDatabase
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    PlayerConnection(context, binder, db, scope)
}

fun getGlobalPlayerConnection(): PlayerConnection = playerConnectionInstance

private val downloadUtilInstance: DownloadUtil by lazy { DownloadUtil() }

fun getGlobalDownloadUtil(): DownloadUtil = downloadUtilInstance

private val syncUtilsInstance: SyncUtils by lazy {
    val context = android.content.DummyContext()
    val db = androidx.hilt.navigation.compose.getGlobalMusicDatabase() as MusicDatabase
    SyncUtils(db, context)
}

fun getGlobalSyncUtils(): SyncUtils = syncUtilsInstance

val LocalDatabase = staticCompositionLocalOf<MusicDatabase> {
    androidx.hilt.navigation.compose.getGlobalMusicDatabase() as MusicDatabase
}
val LocalPlayerConnection = staticCompositionLocalOf<PlayerConnection?> { getGlobalPlayerConnection() }
val LocalPlayerAwareWindowInsets = compositionLocalOf<WindowInsets> { WindowInsets(0, 0, 0, 0) }
val LocalDownloadUtil = staticCompositionLocalOf<DownloadUtil> { getGlobalDownloadUtil() }
val LocalSyncUtils = staticCompositionLocalOf<SyncUtils> { getGlobalSyncUtils() }
