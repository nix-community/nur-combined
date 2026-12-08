package moe.rukamori.archivetune.db

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.TypeConverters
import androidx.room.Transactor
import androidx.room.immediateTransaction
import androidx.room.useWriterConnection
import androidx.sqlite.SQLiteConnection
import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import moe.rukamori.archivetune.db.entities.*
import java.io.File
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import kotlin.coroutines.resume
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeout

@Database(
    entities = [
        SongEntity::class,
        ArtistEntity::class,
        AlbumEntity::class,
        PlaylistEntity::class,
        PodcastEntity::class,
        SongArtistMap::class,
        SongAlbumMap::class,
        AlbumArtistMap::class,
        PlaylistSongMap::class,
        SearchHistory::class,
        FormatEntity::class,
        LyricsEntity::class,
        LocalMusicAlias::class,
        Event::class,
        RelatedSongMap::class,
        SetVideoIdEntity::class,
        PlayCountEntity::class,
        TagEntity::class,
        PlaylistTagMap::class,
        LibraryTopMixEntity::class,
        LibraryTopMixSongMap::class,
        LyricsSyncOffsetEntity::class,
    ],
    views = [
        LibrarySongArtistMap::class,
        SortedSongArtistMap::class,
        SortedSongAlbumMap::class,
        PlaylistSongMapPreview::class,
    ],
    version = 41,
    exportSchema = false
)
@TypeConverters(Converters::class)
abstract class InternalDatabase : RoomDatabase() {
    abstract val dao: DatabaseDao

    abstract val recapDao: moe.rukamori.archivetune.recap.RecapDao

    companion object {
        const val DB_NAME = "song.db"

        fun newInstance(context: Context): MusicDatabase {
            val dbFile = context.getDatabasePath(DB_NAME).apply { parentFile?.mkdirs() }

            // Backward compatibility: migrate legacy .archivetune.db from user.dir if present
            val legacyDb = File(System.getProperty("user.dir"), ".archivetune.db")
            if (legacyDb.exists() && !dbFile.exists()) {
                try {
                    legacyDb.copyTo(dbFile, overwrite = false)
                } catch (_: Throwable) {}
            }

            // Room's KMP runtime keeps blocking DAO functions working on the JVM through the
            // androidx.room.util shims in RoomJvmSupport.kt, which need a query coroutine context.
            val db = Room.databaseBuilder<InternalDatabase>(
                name = dbFile.absolutePath,
                factory = { InternalDatabase_Impl() },
            )
                .setDriver(BundledSQLiteDriver())
                .setQueryCoroutineContext(Dispatchers.IO)
                .fallbackToDestructiveMigration(dropAllTables = true)
                .fallbackToDestructiveMigrationOnDowngrade(dropAllTables = true)
                .build()
            return MusicDatabase(db)
        }
    }
}

class MusicDatabase(
    private val delegate: InternalDatabase,
) : DatabaseDao by delegate.dao {

    private val queryExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "archivetune-db-query").apply { isDaemon = true }
    }
    private val transactionExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "archivetune-db-tx").apply { isDaemon = true }
    }

    val recapDao: moe.rukamori.archivetune.recap.RecapDao
        get() = delegate.recapDao

    fun recapChanges(): Flow<Unit> =
        delegate.invalidationTracker
            .createFlow(
                "event",
                "song",
                "artist",
                "album",
                "song_artist_map",
                "song_album_map",
                "album_artist_map",
            ).map { }

    fun query(block: MusicDatabase.() -> Unit) =
        queryExecutor.execute {
            block(this@MusicDatabase)
        }

    fun transaction(block: MusicDatabase.() -> Unit) =
        transactionExecutor.execute {
            androidx.room.util.performBlocking(delegate, isReadOnly = false, inTransaction = true) {
                block(this@MusicDatabase)
            }
        }

    suspend fun awaitIdle(timeoutMs: Long = 5_000L) {
        withTimeout(timeoutMs) {
            awaitExecutor(queryExecutor)
            awaitExecutor(transactionExecutor)
        }
    }

    suspend fun <R> withTransaction(block: suspend MusicDatabase.() -> R): R =
        delegate.useWriterConnection { transactor ->
            transactor.immediateTransaction {
                // Upstream blocks call blocking DAO functions, which need the transaction's own
                // writer connection; acquiring another one from the pool would deadlock.
                val connection = transactor.rawConnection()
                if (connection == null) {
                    block(this@MusicDatabase)
                } else {
                    androidx.room.util.withTransactionConnection(delegate, connection) {
                        block(this@MusicDatabase)
                    }
                }
            }
        }

    /**
     * The connection behind a pool [Transactor]. `RawConnectionAccessor` belongs to Room's
     * internal package, so reach it reflectively rather than depending on its visibility.
     */
    private fun Transactor.rawConnection(): SQLiteConnection? =
        runCatching {
            javaClass.methods
                .firstOrNull { method -> method.name == "getRawConnection" && method.parameterCount == 0 }
                ?.apply { isAccessible = true }
                ?.invoke(this) as? SQLiteConnection
        }.getOrNull()

    class OpenHelperShim {
        val writableDatabase: WritableDatabaseShim = WritableDatabaseShim()
    }

    class WritableDatabaseShim {
        val version: Int = 41

        // Room KMP has no SupportSQLiteOpenHelper; callers already checkpoint WAL before copying.
        fun beginTransactionNonExclusive() {}

        fun endTransaction() {}
    }

    val openHelper: OpenHelperShim = OpenHelperShim()

    fun close() {
        queryExecutor.shutdown()
        transactionExecutor.shutdown()
        delegate.close()
    }

    private suspend fun awaitExecutor(executor: Executor) {
        suspendCancellableCoroutine { cont ->
            executor.execute {
                if (cont.isActive) cont.resume(Unit)
            }
        }
    }
}
