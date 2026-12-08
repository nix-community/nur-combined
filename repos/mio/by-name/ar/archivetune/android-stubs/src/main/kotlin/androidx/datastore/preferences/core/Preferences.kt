package androidx.datastore.preferences.core

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.DesktopPreferenceStore

open class MutablePreferences(
    internal val values: java.util.concurrent.ConcurrentHashMap<String, Any> = java.util.concurrent.ConcurrentHashMap()
) : Preferences() {

    @Suppress("UNCHECKED_CAST")
    override operator fun <T> get(key: Preferences.Key<T>): T? {
        val raw = values[key.name] ?: return null
        return when {
            raw is Boolean -> raw as T
            raw is Int -> raw as T
            raw is Long -> raw as T
            raw is Float -> raw as T
            raw is Double -> raw as T
            raw is String -> {
                val str = raw.toString()
                when (str) {
                    "true" -> (true as? T) ?: (str as T)
                    "false" -> (false as? T) ?: (str as T)
                    else -> {
                        (str.toIntOrNull() as? T)
                            ?: (str.toLongOrNull() as? T)
                            ?: (str.toFloatOrNull() as? T)
                            ?: (str.toDoubleOrNull() as? T)
                            ?: (str as T)
                    }
                }
            }
            raw is Set<*> -> raw as T
            else -> raw as? T
        }
    }

    override fun <T> contains(key: Preferences.Key<T>): Boolean = values.containsKey(key.name)

    override fun asMap(): Map<Preferences.Key<*>, Any> =
        values.mapKeys { (k, _) -> Preferences.Key<Any>(k) }

    operator fun <T> set(key: Preferences.Key<T>, value: T) {
        if (value == null) {
            values.remove(key.name)
        } else {
            values[key.name] = value
        }
    }

    operator fun <T> minusAssign(key: Preferences.Key<T>) {
        values.remove(key.name)
    }

    @Suppress("UNCHECKED_CAST")
    fun <T> remove(key: Preferences.Key<T>): T? = values.remove(key.name) as? T

    fun clear() {
        values.clear()
    }

    override fun toMutablePreferences(): MutablePreferences =
        MutablePreferences(java.util.concurrent.ConcurrentHashMap(values))
}

abstract class Preferences {
    abstract operator fun <T> get(key: Key<T>): T?
    open fun <T> contains(key: Key<T>): Boolean = false
    abstract fun asMap(): Map<Key<*>, Any>
    open fun toMutablePreferences(): MutablePreferences = MutablePreferences()
    open class Key<T>(val name: String = "") {
        override fun equals(other: Any?): Boolean = other is Key<*> && other.name == name

        override fun hashCode(): Int = name.hashCode()

        override fun toString(): String = "Preferences.Key(name=$name)"
    }
    companion object { }
}

fun booleanPreferencesKey(name: String): Preferences.Key<Boolean> = Preferences.Key(name)

fun doublePreferencesKey(name: String): Preferences.Key<Double> = Preferences.Key(name)

suspend fun DataStore<Preferences>.edit(transform: suspend (MutablePreferences) -> Unit): Preferences {
    val store = DesktopPreferenceStore
    transform(store.currentPreferences)
    store.saveToDisk()
    store.notifyChanged()
    return store.currentPreferences.toMutablePreferences()
}

fun floatPreferencesKey(name: String): Preferences.Key<Float> = Preferences.Key(name)

fun intPreferencesKey(name: String): Preferences.Key<Int> = Preferences.Key(name)

fun longPreferencesKey(name: String): Preferences.Key<Long> = Preferences.Key(name)

fun stringPreferencesKey(name: String): Preferences.Key<String> = Preferences.Key(name)

fun stringSetPreferencesKey(name: String): Preferences.Key<Set<String>> = Preferences.Key(name)
