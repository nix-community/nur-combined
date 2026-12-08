package org.json

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.longOrNull

class JSONException(message: String?, cause: Throwable? = null) : Exception(message, cause)

private val jsonParser = Json { isLenient = true }

private fun fromJsonElement(el: JsonElement): Any? = when (el) {
    is JsonNull -> null
    is JsonObject -> JSONObject().apply { el.forEach { (k, v) -> put(k, fromJsonElement(v)) } }
    is JsonArray -> JSONArray().apply { el.forEach { put(fromJsonElement(it)) } }
    is JsonPrimitive -> when {
        el.isString -> el.content
        el.booleanOrNull != null -> el.booleanOrNull
        el.longOrNull != null -> el.longOrNull
        el.doubleOrNull != null -> el.doubleOrNull
        else -> el.content
    }
}

private fun encodeJsonValue(value: Any?): String = when (value) {
    null, JSONObject.NULL -> "null"
    is String -> JSONObject.quote(value)
    is JSONObject, is JSONArray, is Boolean, is Number -> value.toString()
    else -> JSONObject.quote(value.toString())
}

class JSONObject {
    private val map = LinkedHashMap<String, Any?>()

    constructor()
    constructor(map: Map<*, *>) {
        map.forEach { (k, v) -> this.map[k.toString()] = v }
    }
    constructor(json: String) {
        val el = try {
            jsonParser.parseToJsonElement(json)
        } catch (e: Exception) {
            throw JSONException("Invalid JSON object: ${e.message}", e)
        }
        val obj = el as? JsonObject ?: throw JSONException("Value is not a JSONObject")
        obj.forEach { (k, v) -> map[k] = fromJsonElement(v) }
    }

    companion object {
        @JvmField
        val NULL: Any = Any()

        @JvmStatic
        fun quote(value: String): String = JsonPrimitive(value).toString()
    }

    fun put(name: String, value: Any?): JSONObject = apply { map[name] = value }

    fun get(name: String): Any = map[name] ?: throw JSONException("No value for $name")
    fun opt(name: String): Any? = map[name]?.takeIf { it !== NULL }
    fun isNull(name: String): Boolean = !has(name) || map[name] == null || map[name] === NULL

    fun getString(name: String): String = opt(name)?.toString() ?: throw JSONException("No value for $name")
    @JvmOverloads fun optString(name: String, fallback: String = ""): String = opt(name)?.toString() ?: fallback

    fun getInt(name: String): Int =
        (opt(name) as? Number)?.toInt() ?: opt(name)?.toString()?.toIntOrNull() ?: throw JSONException("Not an int: $name")
    @JvmOverloads fun optInt(name: String, fallback: Int = 0): Int =
        (opt(name) as? Number)?.toInt() ?: opt(name)?.toString()?.toIntOrNull() ?: fallback

    fun getLong(name: String): Long =
        (opt(name) as? Number)?.toLong() ?: opt(name)?.toString()?.toLongOrNull() ?: throw JSONException("Not a long: $name")
    @JvmOverloads fun optLong(name: String, fallback: Long = 0L): Long =
        (opt(name) as? Number)?.toLong() ?: opt(name)?.toString()?.toLongOrNull() ?: fallback

    fun getDouble(name: String): Double =
        (opt(name) as? Number)?.toDouble() ?: opt(name)?.toString()?.toDoubleOrNull() ?: throw JSONException("Not a double: $name")
    @JvmOverloads fun optDouble(name: String, fallback: Double = 0.0): Double =
        (opt(name) as? Number)?.toDouble() ?: opt(name)?.toString()?.toDoubleOrNull() ?: fallback

    fun getBoolean(name: String): Boolean =
        (opt(name) as? Boolean) ?: opt(name)?.toString()?.toBooleanStrictOrNull() ?: throw JSONException("Not a boolean: $name")
    @JvmOverloads fun optBoolean(name: String, fallback: Boolean = false): Boolean =
        (opt(name) as? Boolean) ?: opt(name)?.toString()?.toBooleanStrictOrNull() ?: fallback

    fun getJSONObject(name: String): JSONObject = (opt(name) as? JSONObject) ?: throw JSONException("Not a JSONObject: $name")
    fun optJSONObject(name: String): JSONObject? = opt(name) as? JSONObject

    fun getJSONArray(name: String): JSONArray = (opt(name) as? JSONArray) ?: throw JSONException("Not a JSONArray: $name")
    fun optJSONArray(name: String): JSONArray? = opt(name) as? JSONArray

    fun has(name: String): Boolean = map.containsKey(name)
    fun remove(name: String): Any? = map.remove(name)
    fun length(): Int = map.size
    fun keys(): Iterator<String> = map.keys.iterator()

    override fun toString(): String =
        map.entries.joinToString(",", prefix = "{", postfix = "}") { (k, v) ->
            "${quote(k)}:${encodeJsonValue(v)}"
        }
}

class JSONArray {
    private val list = mutableListOf<Any?>()

    constructor()
    constructor(json: String) {
        val el = try {
            jsonParser.parseToJsonElement(json)
        } catch (e: Exception) {
            throw JSONException("Invalid JSON array: ${e.message}", e)
        }
        val arr = el as? JsonArray ?: throw JSONException("Value is not a JSONArray")
        arr.forEach { list.add(fromJsonElement(it)) }
    }
    constructor(collection: Collection<*>) {
        list.addAll(collection)
    }

    fun put(value: Any?): JSONArray = apply { list.add(value) }

    fun length(): Int = list.size
    fun get(index: Int): Any = list.getOrNull(index)?.takeIf { it !== JSONObject.NULL } ?: throw JSONException("Index $index is null")
    fun opt(index: Int): Any? = list.getOrNull(index)?.takeIf { it !== JSONObject.NULL }
    fun getString(index: Int): String = opt(index)?.toString() ?: throw JSONException("Index $index is null")
    @JvmOverloads fun optString(index: Int, fallback: String = ""): String = opt(index)?.toString() ?: fallback
    fun getInt(index: Int): Int =
        (opt(index) as? Number)?.toInt() ?: opt(index)?.toString()?.toIntOrNull() ?: throw JSONException("Not an int at $index")
    @JvmOverloads fun optInt(index: Int, fallback: Int = 0): Int =
        (opt(index) as? Number)?.toInt() ?: opt(index)?.toString()?.toIntOrNull() ?: fallback
    fun getLong(index: Int): Long =
        (opt(index) as? Number)?.toLong() ?: opt(index)?.toString()?.toLongOrNull() ?: throw JSONException("Not a long at $index")
    @JvmOverloads fun optLong(index: Int, fallback: Long = 0L): Long =
        (opt(index) as? Number)?.toLong() ?: opt(index)?.toString()?.toLongOrNull() ?: fallback
    fun getJSONObject(index: Int): JSONObject = (opt(index) as? JSONObject) ?: throw JSONException("Index $index is not a JSONObject")
    fun optJSONObject(index: Int): JSONObject? = opt(index) as? JSONObject
    fun getJSONArray(index: Int): JSONArray = (opt(index) as? JSONArray) ?: throw JSONException("Index $index is not a JSONArray")
    fun optJSONArray(index: Int): JSONArray? = opt(index) as? JSONArray

    override fun toString(): String =
        list.joinToString(",", prefix = "[", postfix = "]", transform = ::encodeJsonValue)
}

/** Minimal JSON pull reader used by :modules to validate a single value. */
class JSONTokener(private val text: String) {
    private var pos = 0

    private fun skipWhitespace() {
        while (pos < text.length && text[pos].isWhitespace()) pos++
    }

    fun nextClean(): Char {
        skipWhitespace()
        return if (pos < text.length) text[pos++] else '\u0000'
    }

    fun nextValue(): Any? {
        skipWhitespace()
        if (pos >= text.length) throw JSONException("End of input")
        val remaining = text.substring(pos)
        pos = text.length
        val el = try {
            jsonParser.parseToJsonElement(remaining)
        } catch (e: Exception) {
            throw JSONException("Invalid value: ${e.message}", e)
        }
        return fromJsonElement(el) ?: JSONObject.NULL
    }
}
