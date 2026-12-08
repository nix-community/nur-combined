package androidx.hilt.navigation.compose

import android.app.Application
import android.content.Context
import android.content.DummyContext
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.navigation.NavController
import androidx.navigation.compose.LocalCurrentBackStackEntry
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emptyFlow
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Modifier
import java.lang.reflect.Proxy

@Composable
inline fun <reified VM : ViewModel> hiltViewModel(): VM {
    val backStackEntry = LocalCurrentBackStackEntry.current
        ?: NavController.globalInstance?.currentBackStackEntry
    val savedStateHandle = backStackEntry?.savedStateHandle
    return remember(backStackEntry, VM::class.java) {
        _createViewModelInstance(VM::class.java, savedStateHandle) as VM
    }
}

private val musicDatabaseInstance: Any? by lazy {
    try {
        val clazz = Class.forName("moe.rukamori.archivetune.db.InternalDatabase")
        val companion = clazz.getField("Companion").get(null)
        val method = companion.javaClass.methods.first { it.name == "newInstance" && it.parameterCount == 1 }
        method.invoke(companion, DummyContext())
    } catch (e: InvocationTargetException) {
        throw e.targetException ?: e
    }
}

fun getGlobalMusicDatabase(): Any? = musicDatabaseInstance

private fun resolveCompositionGlobal(methodName: String): Any? = runCatching {
    Class.forName("moe.rukamori.archivetune.CompositionLocalsKt").getMethod(methodName).invoke(null)
}.getOrNull()

private fun resolveSpecialDependency(clazz: Class<*>, savedStateHandle: SavedStateHandle?): Pair<Boolean, Any?> =
    when {
        Context::class.java.isAssignableFrom(clazz) ->
            true to if (clazz.name == "android.app.Application") Application() else DummyContext()
        clazz.name == "androidx.lifecycle.SavedStateHandle" -> true to (savedStateHandle ?: SavedStateHandle())
        clazz.name == "moe.rukamori.archivetune.db.MusicDatabase" -> true to getGlobalMusicDatabase()
        clazz.name == "moe.rukamori.archivetune.playback.PlayerConnection" ->
            true to resolveCompositionGlobal("getGlobalPlayerConnection")
        clazz.name == "moe.rukamori.archivetune.playback.DownloadUtil" ->
            true to resolveCompositionGlobal("getGlobalDownloadUtil")
        clazz.name == "moe.rukamori.archivetune.utils.SyncUtils" ->
            true to resolveCompositionGlobal("getGlobalSyncUtils")
        else -> false to null
    }

private fun defaultForPrimitive(clazz: Class<*>): Pair<Boolean, Any?> = when (clazz) {
    Int::class.java -> true to 0
    Boolean::class.java -> true to false
    String::class.java -> true to ""
    Long::class.java -> true to 0L
    Float::class.java -> true to 0f
    Double::class.java -> true to 0.0
    else -> false to null
}

fun _createViewModelInstance(clazz: Class<*>, savedStateHandle: SavedStateHandle? = null): Any? {
    resolveSpecialDependency(clazz, savedStateHandle).let { (matched, value) -> if (matched) return value }
    defaultForPrimitive(clazz).let { (matched, value) -> if (matched) return value }

    if (clazz.isInterface) {
        return Proxy.newProxyInstance(clazz.classLoader, arrayOf(clazz)) { _, method, _ ->
            val ret = method.returnType
            defaultForPrimitive(ret).let { (matched, value) -> if (matched) return@newProxyInstance value }
            when (ret.name) {
                "kotlinx.coroutines.flow.Flow" -> emptyFlow<Any>()
                "kotlinx.coroutines.flow.StateFlow" -> MutableStateFlow<Any?>(null)
                else -> _createViewModelInstance(ret, savedStateHandle)
            }
        }
    }
    if (Modifier.isAbstract(clazz.modifiers)) return null

    try {
        val constructor = clazz.declaredConstructors.firstOrNull { c ->
            c.annotations.any { it.annotationClass.java.name == "javax.inject.Inject" }
        } ?: clazz.constructors.firstOrNull { !it.isSynthetic }
            ?: clazz.declaredConstructors.firstOrNull { !it.isSynthetic }
            ?: clazz.constructors.firstOrNull()
            ?: clazz.declaredConstructors.firstOrNull()

        if (constructor != null) {
            constructor.isAccessible = true
            val args = constructor.parameterTypes.map { _createViewModelInstance(it, savedStateHandle) }
            return constructor.newInstance(*args.toTypedArray())
        }
    } catch (e: Throwable) {
        System.err.println("[HiltViewModel] Failed to construct ${clazz.name}: $e")
        return allocateFallback(clazz, savedStateHandle)
    }
    return null
}

private fun allocateFallback(clazz: Class<*>, savedStateHandle: SavedStateHandle?): Any? = runCatching {
    val unsafeClass = Class.forName("sun.misc.Unsafe")
    val unsafe = unsafeClass.getDeclaredField("theUnsafe").apply { isAccessible = true }.get(null)
    val instance = unsafeClass.getMethod("allocateInstance", Class::class.java).invoke(unsafe, clazz) ?: return null
    var cur: Class<*>? = clazz
    while (cur != null && cur != Any::class.java) {
        for (field in cur.declaredFields) {
            runCatching {
                field.isAccessible = true
                if (field.get(instance) == null) {
                    val (matched, dep) = resolveSpecialDependency(field.type, savedStateHandle)
                    when {
                        matched -> field.set(instance, dep)
                        field.type.name == "kotlinx.coroutines.flow.StateFlow" ||
                            field.type.name == "kotlinx.coroutines.flow.MutableStateFlow" ->
                            field.set(instance, MutableStateFlow<Any?>(null))
                    }
                }
            }
        }
        cur = cur.superclass
    }
    instance
}.getOrNull()
