package android.os

import java.awt.EventQueue
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

open class Looper private constructor(private val explicitThread: Thread? = null) {
    open val thread: Thread
        get() = explicitThread ?: mainThread

    companion object {
        private val mainThread: Thread = Thread.currentThread()
        private val mainLooperInstance = Looper()
        private val threadLocalLooper = ThreadLocal<Looper>()

        @JvmStatic
        fun getMainLooper(): Looper = mainLooperInstance

        @JvmStatic
        fun myLooper(): Looper? =
            if (EventQueue.isDispatchThread() || Thread.currentThread() === mainThread) {
                mainLooperInstance
            } else {
                threadLocalLooper.get()
            }

        @JvmStatic
        fun prepareMainLooper() {}

        @JvmStatic
        fun prepare() {
            if (threadLocalLooper.get() == null) {
                threadLocalLooper.set(Looper(Thread.currentThread()))
            }
        }

        @JvmStatic
        fun loop() {}
    }

    open fun quit() {}
    open fun quitSafely() {}
}

open class Handler(val looper: Looper = Looper.getMainLooper()) {
    private val pending = ConcurrentHashMap<Runnable, MutableList<ScheduledFuture<*>>>()

    open fun post(r: Runnable): Boolean {
        EventQueue.invokeLater(r)
        return true
    }

    open fun postDelayed(r: Runnable, delayMillis: Long): Boolean {
        val delay = delayMillis.coerceAtLeast(0L)
        lateinit var future: ScheduledFuture<*>
        future = scheduler.schedule(
            {
                pending.computeIfPresent(r) { _, list ->
                    synchronized(list) { list.remove(future); list.takeIf { it.isNotEmpty() } }
                }
                EventQueue.invokeLater(r)
            },
            delay,
            TimeUnit.MILLISECONDS,
        )
        pending.compute(r) { _, list ->
            (list ?: mutableListOf()).also { synchronized(it) { it.add(future) } }
        }
        return true
    }

    open fun removeCallbacks(r: Runnable) {
        pending.remove(r)?.let { list ->
            synchronized(list) { list.forEach { it.cancel(false) } }
        }
    }

    open fun removeCallbacksAndMessages(token: Any?) {
        pending.keys.toList().forEach(::removeCallbacks)
    }

    open fun sendMessage(msg: Message): Boolean {
        msg.callback?.let { post(it) }
        return true
    }

    open fun obtainMessage(): Message = Message().apply { target = this@Handler }
    open fun obtainMessage(what: Int): Message = Message().apply { target = this@Handler; this.what = what }
    open fun obtainMessage(what: Int, obj: Any?): Message =
        Message().apply { target = this@Handler; this.what = what; this.obj = obj }

    companion object {
        private val scheduler = Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "android-handler-scheduler").apply { isDaemon = true }
        }
    }
}

class Message {
    var what: Int = 0
    var arg1: Int = 0
    var arg2: Int = 0
    var obj: Any? = null
    var target: Handler? = null
    var callback: Runnable? = null
    fun sendToTarget() {
        target?.sendMessage(this)
    }
}

object Process {
    @JvmStatic
    fun myPid(): Int = ProcessHandle.current().pid().toInt()
    @JvmStatic
    fun myUid(): Int = 0
    @JvmStatic
    fun killProcess(pid: Int) {}
}

object SystemClock {
    @JvmStatic
    fun elapsedRealtime(): Long = System.currentTimeMillis()
    @JvmStatic
    fun uptimeMillis(): Long = System.currentTimeMillis()
    @JvmStatic
    fun elapsedRealtimeNanos(): Long = System.nanoTime()
}

class BatteryManager
class PowerManager

object Environment {
    @JvmStatic
    fun getExternalStorageDirectory(): File = File(System.getProperty("user.home", "/tmp"))
}
