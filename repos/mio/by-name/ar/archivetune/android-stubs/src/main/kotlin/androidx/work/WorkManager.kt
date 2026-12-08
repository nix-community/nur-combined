package androidx.work

import java.util.concurrent.TimeUnit

open class Constraints {
    open class Builder {
        fun setRequiresDeviceIdle(requires: Boolean): Builder = this
        fun setRequiresCharging(requires: Boolean): Builder = this
        fun setRequiresBatteryNotLow(requires: Boolean): Builder = this
        fun setRequiresStorageNotLow(requires: Boolean): Builder = this
        fun setRequiredNetworkType(networkType: NetworkType): Builder = this
        fun build(): Constraints = Constraints()
    }
}

open class ListenableWorker {
    open class Result {
        companion object {
            fun success(): Result = Result()
            fun failure(): Result = Result()
            fun retry(): Result = Result()
        }
    }
}

open class CoroutineWorker(val applicationContext: android.content.Context, params: WorkerParameters) : ListenableWorker() {
    open suspend fun doWork(): Result = Result.success()
}

enum class ExistingPeriodicWorkPolicy {
    KEEP
}

enum class ExistingWorkPolicy { REPLACE, KEEP, APPEND, APPEND_OR_REPLACE }

enum class NetworkType {
    CONNECTED
}

open class OneTimeWorkRequest {
    open class Builder {
        fun setConstraints(constraints: Constraints): Builder = this
        fun setInitialDelay(duration: Long, timeUnit: TimeUnit): Builder = this
        fun build(): OneTimeWorkRequest = OneTimeWorkRequest()
    }
}
inline fun <reified T> OneTimeWorkRequestBuilder(): OneTimeWorkRequest.Builder = OneTimeWorkRequest.Builder()

open class OneTimeWorkRequestBuilder {
    companion object { }
}

inline fun <reified W : ListenableWorker> PeriodicWorkRequestBuilder(
    repeatInterval: Long,
    repeatIntervalTimeUnit: java.util.concurrent.TimeUnit
): PeriodicWorkRequest.Builder = PeriodicWorkRequest.Builder(W::class.java, repeatInterval, repeatIntervalTimeUnit)

inline fun <reified W : ListenableWorker> PeriodicWorkRequestBuilder(
    repeatInterval: Int,
    repeatIntervalTimeUnit: java.util.concurrent.TimeUnit
): PeriodicWorkRequest.Builder = PeriodicWorkRequest.Builder(W::class.java, repeatInterval.toLong(), repeatIntervalTimeUnit)

inline fun <reified W : ListenableWorker> PeriodicWorkRequestBuilder(
    repeatInterval: Long,
    repeatIntervalTimeUnit: java.util.concurrent.TimeUnit,
    flexInterval: Long,
    flexIntervalTimeUnit: java.util.concurrent.TimeUnit
): PeriodicWorkRequest.Builder = PeriodicWorkRequest.Builder(W::class.java, repeatInterval, repeatIntervalTimeUnit)

open class WorkManager {
    companion object {
        fun getInstance(context: android.content.Context): WorkManager = WorkManager()
    }
    open fun enqueueUniquePeriodicWork(uniqueWorkName: String, existingPeriodicWorkPolicy: ExistingPeriodicWorkPolicy, periodicWork: PeriodicWorkRequest) {}
    open fun enqueueUniqueWork(uniqueWorkName: String, existingWorkPolicy: ExistingWorkPolicy, work: OneTimeWorkRequest) {}
    open fun cancelUniqueWork(uniqueWorkName: String) {}
}

open class PeriodicWorkRequest {
    open class Builder(workerClass: Class<out ListenableWorker>, repeatInterval: Long, repeatIntervalTimeUnit: java.util.concurrent.TimeUnit) {
        open fun setConstraints(constraints: Constraints): Builder = this
        open fun build(): PeriodicWorkRequest = PeriodicWorkRequest()
    }
}

open class WorkerParameters {
    companion object { }
}
