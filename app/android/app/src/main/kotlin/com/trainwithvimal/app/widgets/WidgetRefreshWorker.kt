package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.Data
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import es.antonborri.home_widget.HomeWidgetPlugin
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.TimeUnit

/**
 * With the app closed (D-125): fetches `GET me/widget/` with the widget key about every 30 minutes (Android runs it
 * when the phone allows, online only) and redraws the widgets. A refused key (logged out on this device / account
 * paused) turns the widgets to "Sign in to see your day".
 */
class WidgetRefreshWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {
    override fun doWork(): Result {
        val ctx = applicationContext
        val d = WidgetData(ctx)
        val api = d.apiBase ?: return Result.success()
        val key = d.key ?: return Result.success()
        return try {
            val (code, body) = Http.call("GET", api + "me/widget/", key, null, null)
            when {
                code == 200 -> {
                    HomeWidgetPlugin.getData(ctx).edit().putString("twv_json", body)
                        .putString("twv_saved_at", System.currentTimeMillis().toString()).putString("twv_signed", "1").apply()
                    WidgetData.redrawAll(ctx)
                    Result.success()
                }
                code == 401 || code == 403 -> {
                    HomeWidgetPlugin.getData(ctx).edit().putString("twv_signed", "0").remove("twv_key").remove("twv_json").apply()
                    WidgetData.redrawAll(ctx)
                    Result.success()
                }
                else -> Result.retry()
            }
        } catch (_: Exception) {
            Result.retry()
        }
    }

    companion object {
        private const val PERIODIC = "twv_widget_refresh"
        private const val NOW = "twv_widget_refresh_now"

        private val online = Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()

        /** Every 30 minutes while a TWV widget is on the home screen (kept, not restarted, on each redraw). */
        fun keepScheduled(ctx: Context) {
            val req = PeriodicWorkRequestBuilder<WidgetRefreshWorker>(30, TimeUnit.MINUTES).setConstraints(online).build()
            WorkManager.getInstance(ctx).enqueueUniquePeriodicWork(PERIODIC, ExistingPeriodicWorkPolicy.KEEP, req)
        }

        /** Once, soon (after the Log water popup saved). */
        fun now(ctx: Context) {
            val req = OneTimeWorkRequestBuilder<WidgetRefreshWorker>().setConstraints(online).build()
            WorkManager.getInstance(ctx).enqueueUniqueWork(NOW, ExistingWorkPolicy.REPLACE, req)
        }

        /** The last TWV widget was removed: stop fetching. */
        fun stopIfNoWidgets(ctx: Context) {
            val m = AppWidgetManager.getInstance(ctx)
            val any = listOf(TodayWidget::class.java, WaterWidget::class.java, WorkoutWidget::class.java, FoodWidget::class.java)
                .any { m.getAppWidgetIds(ComponentName(ctx, it)).isNotEmpty() }
            if (!any) WorkManager.getInstance(ctx).cancelUniqueWork(PERIODIC)
        }
    }
}

/**
 * The Log water popup's save (D-125): `POST me/widget/water/ {"total", "date"}` with an `Idempotency-Key`, sent when
 * the phone is online (retried until then), so water logged offline is not lost and never saved twice.
 */
class WaterSyncWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {
    override fun doWork(): Result {
        val ctx = applicationContext
        val d = WidgetData(ctx)
        val api = d.apiBase ?: return Result.failure()
        val key = d.key ?: return Result.failure()
        val total = inputData.getInt("total", -1)
        val date = inputData.getString("date") ?: return Result.failure()
        val idem = inputData.getString("idem") ?: return Result.failure()
        if (total < 0) return Result.failure()
        return try {
            val (code, _) = Http.call("POST", api + "me/widget/water/", key, "{\"total\":$total,\"date\":\"$date\"}", idem)
            when {
                code in 200..299 -> {
                    WidgetRefreshWorker.now(ctx)
                    Result.success()
                }
                code == 400 || code == 401 || code == 403 || code == 409 -> Result.failure() // refused: retrying won't help
                else -> Result.retry()
            }
        } catch (_: Exception) {
            Result.retry()
        }
    }

    companion object {
        fun enqueue(ctx: Context, total: Int, date: String) {
            val data = Data.Builder().putInt("total", total).putString("date", date)
                .putString("idem", "widget-water-" + UUID.randomUUID().toString()).build()
            val req = OneTimeWorkRequestBuilder<WaterSyncWorker>()
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                .setInputData(data).build()
            // one water total per day: a newer save replaces one still waiting to be sent
            WorkManager.getInstance(ctx).enqueueUniqueWork("twv_widget_water_$date", ExistingWorkPolicy.REPLACE, req)
        }
    }
}

/** A tiny JSON call with the widget key (no extra libraries). */
object Http {
    fun call(method: String, url: String, key: String, json: String?, idem: String?): Pair<Int, String> {
        val c = URL(url).openConnection() as HttpURLConnection
        try {
            c.requestMethod = method
            c.connectTimeout = 12_000
            c.readTimeout = 20_000
            c.setRequestProperty("Authorization", "Widget $key")
            c.setRequestProperty("Accept", "application/json")
            c.setRequestProperty("X-Client", "android-widget")
            if (idem != null) c.setRequestProperty("Idempotency-Key", idem)
            if (json != null) {
                c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json")
                c.outputStream.use { it.write(json.toByteArray()) }
            }
            val code = c.responseCode
            val body = (if (code in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
            return code to body
        } finally {
            c.disconnect()
        }
    }
}
