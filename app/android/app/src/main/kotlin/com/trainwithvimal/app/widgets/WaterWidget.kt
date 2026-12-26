package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetProvider

/** Water widget 2×2 (D-125): ring with today's water of the target and Log water (opens the Log water popup). */
class WaterWidget : HomeWidgetProvider() {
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
        val rv = RemoteViews(ctx.packageName, R.layout.twv_widget_water)
        val accent = d.accent()
        rv.setInt(R.id.water_hd_ic, "setColorFilter", d.color(R.color.twv_w_text2))
        if (!d.signedIn) {
            WidgetData.signedOut(ctx, rv, R.id.water_main, R.id.water_signin, R.id.water_signin_btn_bg, R.id.water_signin_btn_ic,
                R.id.water_signin_btn_tx, R.id.water_signin_btn, R.id.water_root, accent)
            return rv
        }
        Common.updated(rv, R.id.water_upd, d)
        val w = d.day?.optJSONObject("food")?.optJSONObject("water")
        if (w == null || !w.optBoolean("assigned")) {
            rv.setViewVisibility(R.id.water_btn, View.GONE)
            rv.setViewVisibility(R.id.water_na, View.VISIBLE)
            rv.setTextViewText(R.id.water_na, if (w == null) "Open the app to update" else "Water not assigned")
            rv.setTextViewText(R.id.water_now, "–")
            rv.setTextViewText(R.id.water_of, "")
            rv.setImageViewBitmap(R.id.water_ring, WidgetData.ring(ctx, 68, d.color(R.color.twv_w_line), emptyList()))
            rv.setOnClickPendingIntent(R.id.water_root, WidgetData.open(ctx, "/food"))
            return rv
        }
        val ml = w.optInt("ml")
        val goal = w.optInt("goal_ml", 3000).coerceAtLeast(1)
        val done = ml >= goal
        rv.setTextViewText(R.id.water_now, WidgetData.litres(ml))
        rv.setTextViewText(R.id.water_of, "of " + WidgetData.litres(goal))
        rv.setImageViewBitmap(R.id.water_ring, WidgetData.ring(ctx, 68, d.color(R.color.twv_w_line),
            listOf(ml.toFloat() / goal to if (done) d.color(R.color.twv_w_ok_solid) else accent)))
        rv.setViewVisibility(R.id.water_na, View.GONE)
        rv.setViewVisibility(R.id.water_btn, View.VISIBLE)
        rv.setTextViewText(R.id.water_btn_tx, if (done) "Goal reached" else "Log water")
        WidgetData.tintButton(rv, R.id.water_btn, R.id.water_btn_bg, R.id.water_btn_ic, R.id.water_btn_tx,
            if (done) d.color(R.color.twv_w_ok_solid) else accent, true)
        rv.setViewVisibility(R.id.water_btn_ic, if (done) View.GONE else View.VISIBLE)
        val popup = WidgetData.waterPopup(ctx)
        rv.setOnClickPendingIntent(R.id.water_root, popup)
        rv.setOnClickPendingIntent(R.id.water_btn, popup)
        return rv
    }
}
