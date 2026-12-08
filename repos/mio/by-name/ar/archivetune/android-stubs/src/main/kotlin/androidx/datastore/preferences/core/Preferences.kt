package androidx.datastore.preferences.core

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.DesktopPreferenceStore
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.util.concurrent.ConcurrentHashMap

enum class PreferenceValueType {
    BOOLEAN,
    INT,
    LONG,
    FLOAT,
    DOUBLE,
    STRING,
    STRING_SET,
}

open class MutablePreferences(
    internal val values: ConcurrentHashMap<String, Any> = ConcurrentHashMap(),
) : Preferences() {

    @Suppress("UNCHECKED_CAST")
    override operator fun <T> get(key: Key<T>): T? {
        val raw = values[key.name] ?: return null
        val converted: Any? = when (key.valueType) {
            PreferenceValueType.BOOLEAN -> (raw as? Boolean) ?: raw.toString().toBooleanStrictOrNull()
            PreferenceValueType.INT -> (raw as? Number)?.toInt() ?: raw.toString().toIntOrNull()
            PreferenceValueType.LONG -> (raw as? Number)?.toLong() ?: raw.toString().toLongOrNull()
            PreferenceValueType.FLOAT -> (raw as? Number)?.toFloat() ?: raw.toString().toFloatOrNull()
            PreferenceValueType.DOUBLE -> (raw as? Number)?.toDouble() ?: raw.toString().toDoubleOrNull()
            PreferenceValueType.STRING -> raw as? String ?: raw.toString()
            PreferenceValueType.STRING_SET -> when (raw) {
                is Set<*> -> raw.filterIsInstance<String>().toSet()
                is String -> decodeStringSet(raw)
                else -> null
            }
            null -> raw
        }
        return converted as? T
    }

    override fun <T> contains(key: Key<T>): Boolean = values.containsKey(key.name)

    override fun asMap(): Map<Key<*>, Any> =
        values.mapKeys { (k, _) -> Key<Any>(k) }

    operator fun <T> set(key: Key<T>, value: T) {
        if (value == null) values.remove(key.name) else values[key.name] = value
    }

    operator fun <T> minusAssign(key: Key<T>) {
        values.remove(key.name)
    }

    @Suppress("UNCHECKED_CAST")
    fun <T> remove(key: Key<T>): T? = values.remove(key.name) as? T

    fun clear() {
        values.clear()
    }

    override fun toMutablePreferences(): MutablePreferences =
        MutablePreferences(ConcurrentHashMap(values))

    companion object {
        internal fun encodeValue(value: Any): String = when (value) {
            is Set<*> -> JsonArray(value.map { JsonPrimitive(it.toString()) }).toString()
            else -> value.toString()
        }

        private fun decodeStringSet(raw: String): Set<String> {
            val trimmed = raw.trim()
            if (trimmed.isEmpty()) return emptySet()
            return runCatching {
                val arr = Json.parseToJsonElement(trimmed) as? JsonArray ?: return@runCatching null
                arr.mapNotNull { it.jsonPrimitive.contentOrNull }.toSet()
            }.getOrNull()
                ?: trimmed.removePrefix("[").removeSuffix("]")
                    .split(',').map { it.trim() }.filter { it.isNotEmpty() }.toSet()
        }
    }
}

abstract class Preferences {
    abstract operator fun <T> get(key: Key<T>): T?
    open fun <T> contains(key: Key<T>): Boolean = false
    abstract fun asMap(): Map<Key<*>, Any>
    open fun toMutablePreferences(): MutablePreferences = MutablePreferences()

    open class Key<T>(
        val name: String = "",
        internal val valueType: PreferenceValueType? = null,
    ) {
        override fun equals(other: Any?): Boolean = other is Key<*> && other.name == name
        override fun hashCode(): Int = name.hashCode()
        override fun toString(): String = "Preferences.Key(name=$name)"
    }

    companion object
}

fun booleanPreferencesKey(name: String): Preferences.Key<Boolean> =
    Preferences.Key(name, PreferenceValueType.BOOLEAN)

fun intPreferencesKey(name: String): Preferences.Key<Int> =
    Preferences.Key(name, PreferenceValueType.INT)

fun longPreferencesKey(name: String): Preferences.Key<Long> =
    Preferences.Key(name, PreferenceValueType.LONG)

fun floatPreferencesKey(name: String): Preferences.Key<Float> =
    Preferences.Key(name, PreferenceValueType.FLOAT)

fun doublePreferencesKey(name: String): Preferences.Key<Double> =
    Preferences.Key(name, PreferenceValueType.DOUBLE)

fun stringPreferencesKey(name: String): Preferences.Key<String> =
    Preferences.Key(name, PreferenceValueType.STRING)

fun stringSetPreferencesKey(name: String): Preferences.Key<Set<String>> =
    Preferences.Key(name, PreferenceValueType.STRING_SET)

suspend fun DataStore<Preferences>.edit(transform: suspend (MutablePreferences) -> Unit): Preferences =
    DesktopPreferenceStore.edit(transform)
