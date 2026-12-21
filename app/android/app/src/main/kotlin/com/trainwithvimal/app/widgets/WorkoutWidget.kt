package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetProvider

/** Workout widget 2×2 (D-125): today's workout and Start workout (opens the logger on it). */
class WorkoutWidget : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        WidgetRefreshWorker.keepScheduled(context)
        val d = WidgetData(context)
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, build(context, d))
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        WidgetRefreshWorker.stopIfNoWidgets(context)
    }

    private fun build(ctx: Context, d: WidgetData): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.twv_widget_workout)
        val accent = d.accent()
        rv.setInt(R.id.wk_hd_ic, "setColorFilter", d.color(R.color.twv_w_muted))
        if (!d.signedIn) {
            WidgetData.signedOut(ctx, rv, R.id.wk_main, R.id.wk_signin, R.id.wk_signin_btn_bg, R.id.wk_signin_btn_ic,
                R.id.wk_signin_btn_tx, R.id.wk_signin_btn, R.id.wk_root, accent)
            return rv
        }
        Common.updated(rv, R.id.wk_upd, d)
        rv.setOnClickPendingIntent(R.id.wk_root, WidgetData.open(ctx, "/train"))
        rv.setInt(R.id.wk_done_ic, "setColorFilter", d.color(R.color.twv_w_ok))
        val day = d.day
        val wk = day?.optJSONObject("workout")
        rv.setViewVisibility(R.id.wk_done, View.GONE)
        rv.setViewVisibility(R.id.wk_btn, View.GONE)
        rv.setImageViewResource(R.id.wk_hd_ic, R.drawable.twv_w_ic_dumbbell)
        rv.setTextViewText(R.id.wk_hd_title, "Today’s workout")
        when {
            wk == null -> {
                rv.setTextViewText(R.id.wk_title, "Open the app")
                rv.setTextViewText(R.id.wk_sub, "Your day shows here once the phone is online.")
            }
            wk.optBoolean("no_plan") -> {
                val (t, _) = Common.noPlan(day?.optJSONObject("package_starts"))
                rv.setTextViewText(R.id.wk_title, if (t == "No current plan") t else "Plan starts soon")
                rv.setTextViewText(R.id.wk_sub, t.removePrefix("Your plan starts from ").let { if (it == t) "" else "From $it" })
                if (day?.optJSONObject("package_starts") != null) rv.setOnClickPendingIntent(R.id.wk_root, WidgetData.open(ctx, "/package"))
            }
            wk.optBoolean("is_rest") -> {
                rv.setImageViewResource(R.id.wk_hd_ic, R.drawable.twv_w_ic_moon)
                rv.setTextViewText(R.id.wk_hd_title, "Rest day")
                rv.setTextViewText(R.id.wk_title, "Rest and recover")
                rv.setTextViewText(R.id.wk_sub, wk.optString("rest_note").ifEmpty { "A short walk and some stretching is enough." })
            }
            wk.optBoolean("done") -> {
                rv.setTextViewText(R.id.wk_title, wk.optString("name"))
                rv.setTextViewText(R.id.wk_sub, wk.optString("done_line").removePrefix("Done · "))
                rv.setViewVisibility(R.id.wk_done, View.VISIBLE)
            }
            else -> {
                val n = wk.optInt("exercises")
                val kind = if (wk.optString("kind") == "cardio") "Cardio" else "Strength"
                rv.setTextViewText(R.id.wk_title, wk.optString("name").ifEmpty { "Workout" })
                rv.setTextViewText(R.id.wk_sub, "$kind · " + (if (n == 1) "1 exercise" else "$n exercises"))
                rv.setViewVisibility(R.id.wk_btn, View.VISIBLE)
                val going = wk.optBoolean("in_progress")
                rv.setTextViewText(R.id.wk_btn_tx, if (going) "Continue workout" else "Start workout")
                WidgetData.tintButton(rv, R.id.wk_btn, R.id.wk_btn_bg, R.id.wk_btn_ic, R.id.wk_btn_tx, accent, true)
                val dayId = if (wk.isNull("day_id")) "" else wk.optString("day_id")
                rv.setOnClickPendingIntent(R.id.wk_btn, WidgetData.open(ctx, if (going) "/train/workout" else "/train/workout?start=$dayId"))
            }
        }
        return rv
    }
}
