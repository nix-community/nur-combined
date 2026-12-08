package androidx.datastore.preferences

import android.content.Context
import android.content.DesktopStoragePaths
import androidx.datastore.core.DataMigration
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.Preferences
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.Properties
import kotlin.properties.ReadOnlyProperty

object DesktopPreferenceStore {
    private val configFile: File by lazy {
        File(DesktopStoragePaths.configDir, "preferences.properties")
    }
    private val editMutex = Mutex()

    val currentPreferences: MutablePreferences = MutablePreferences()
    val preferencesFlow: MutableStateFlow<Preferences>

    init {
        loadFromDisk()
        preferencesFlow = MutableStateFlow(currentPreferences.toMutablePreferences())
    }

    private fun loadFromDisk() {
        try {
            if (!configFile.exists()) return
            val prop = Properties()
            FileInputStream(configFile).use { prop.load(it) }
            for (name in prop.stringPropertyNames()) {
                prop.getProperty(name)?.let { currentPreferences.values[name] = it }
            }
        } catch (e: Throwable) {
            System.err.println("[DesktopPreferenceStore] Error loading preferences: ${e.message}")
        }
    }

    @Synchronized
    fun saveToDisk() {
        try {
            val prop = Properties()
            for ((k, v) in currentPreferences.values) {
                prop.setProperty(k, MutablePreferences.encodeValue(v))
            }
            configFile.parentFile?.mkdirs()
            val tmpFile = File.createTempFile(configFile.name, ".tmp", configFile.parentFile)
            FileOutputStream(tmpFile).use { prop.store(it, "ArchiveTune Desktop Preferences") }
            if (!tmpFile.renameTo(configFile)) {
                FileOutputStream(configFile).use { prop.store(it, "ArchiveTune Desktop Preferences") }
                tmpFile.delete()
            }
        } catch (e: Throwable) {
            System.err.println("[DesktopPreferenceStore] Error saving preferences: ${e.message}")
        }
    }

    fun notifyChanged() {
        preferencesFlow.value = currentPreferences.toMutablePreferences()
    }

    suspend fun edit(transform: suspend (MutablePreferences) -> Unit): Preferences =
        editMutex.withLock {
            transform(currentPreferences)
            saveToDisk()
            val snapshot = currentPreferences.toMutablePreferences()
            preferencesFlow.value = snapshot
            snapshot
        }
}

private val sharedDataStore = object : DataStore<Preferences> {
    override val data: Flow<Preferences> get() = DesktopPreferenceStore.preferencesFlow
}

fun preferencesDataStore(
    name: String,
    produceMigrations: (Context) -> List<DataMigration<Preferences>> = { emptyList() },
): ReadOnlyProperty<Context, DataStore<Preferences>> = ReadOnlyProperty { _, _ -> sharedDataStore }
