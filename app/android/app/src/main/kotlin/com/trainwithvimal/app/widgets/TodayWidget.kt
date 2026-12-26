package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

/** Today widget 4×2 (D-125): workout, next meal, water, check-in. Each row opens its page. */
class TodayWidget : HomeWidgetProvider() {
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
        val rv = RemoteViews(ctx.packageName, R.layout.twv_widget_today)
        val accent = d.accent()
        if (!d.signedIn) {
            WidgetData.signedOut(ctx, rv, R.id.today_main, R.id.today_signin, R.id.today_signin_btn_bg, R.id.today_signin_btn_ic,
                R.id.today_signin_btn_tx, R.id.today_signin_btn, R.id.today_root, accent)
            return rv
        }
        rv.setTextViewText(R.id.today_hd_right, d.dayLabel())
        rv.setTextColor(R.id.today_hd_right, accent)
        rv.setOnClickPendingIntent(R.id.today_root, WidgetData.open(ctx, "/home"))
        Common.updated(rv, R.id.today_upd, d, R.id.today_hd_right)
        val day = d.day
        if (day == null) {
            Common.empty(ctx, rv, R.id.today_rows, R.id.today_empty, R.id.today_empty_t, R.id.today_empty_s, R.id.today_empty_btn,
                R.id.today_empty_btn_bg, R.id.today_empty_btn_ic, R.id.today_empty_btn_tx,
                "Open the app to update", "Your day shows here once the phone is online.", null, accent)
            return rv
        }
        val wk = day.getJSONObject("workout")
        val food = day.getJSONObject("food")
        val starts = day.optJSONObject("package_starts")
        if (wk.optBoolean("no_plan") && !food.optBoolean("has_plan")) {
            val (t, s) = Common.noPlan(starts)
            Common.empty(ctx, rv, R.id.today_rows, R.id.today_empty, R.id.today_empty_t, R.id.today_empty_s, R.id.today_empty_btn,
                R.id.today_empty_btn_bg, R.id.today_empty_btn_ic, R.id.today_empty_btn_tx,
                t, s, if (starts != null) "/package" else null, accent)
            return rv
        }
        rv.setViewVisibility(R.id.today_rows, View.VISIBLE)
        rv.setViewVisibility(R.id.today_empty, View.GONE)
        val soft = Common.soft(accent)

        // workout row
        Common.rowIcon(rv, R.id.today_wk_icbg, R.id.today_wk_ic, soft, accent)
        val (wName, wSub, wEm, wEmColor) = Common.workoutLine(d, wk)
        rv.setTextViewText(R.id.today_wk_name, wName)
        rv.setTextViewText(R.id.today_wk_sub, wSub)
        rv.setTextViewText(R.id.today_wk_em, wEm)
        rv.setTextColor(R.id.today_wk_em, wEmColor)
        rv.setOnClickPendingIntent(R.id.today_wk, WidgetData.open(ctx, "/train"))

        // meal row
        Common.rowIcon(rv, R.id.today_meal_icbg, R.id.today_meal_ic, d.color(R.color.twv_w_ok_bg), d.color(R.color.twv_w_ok))
        val nm = food.optJSONObject("next_meal")
        when {
            !food.optBoolean("has_plan") -> {
                rv.setTextViewText(R.id.today_meal_name, "Food")
                rv.setTextViewText(R.id.today_meal_sub, "No meal plan")
                rv.setTextViewText(R.id.today_meal_em, "")
                rv.setOnClickPendingIntent(R.id.today_meal, WidgetData.open(ctx, "/food"))
            }
            nm == null -> {
                rv.setTextViewText(R.id.today_meal_name, "Food")
                rv.setTextViewText(R.id.today_meal_sub, if (food.optBoolean("all_logged")) "All meals logged for today" else "No meals today")
                rv.setTextViewText(R.id.today_meal_em, if (food.optBoolean("all_logged")) "✓" else "")
                rv.setTextColor(R.id.today_meal_em, d.color(R.color.twv_w_ok))
                rv.setOnClickPendingIntent(R.id.today_meal, WidgetData.open(ctx, "/food"))
            }
            else -> {
                rv.setTextViewText(R.id.today_meal_name, nm.optString("name"))
                rv.setTextViewText(R.id.today_meal_sub, (if (nm.optString("pill") == "to_log") "To log · " else "Up next · ") + WidgetData.time(nm.optString("time")))
                rv.setTextViewText(R.id.today_meal_em, WidgetData.kcal(nm.optInt("kcal")) + " kcal")
                rv.setTextColor(R.id.today_meal_em, d.color(R.color.twv_w_text))
                rv.setOnClickPendingIntent(R.id.today_meal, WidgetData.open(ctx, "/food?meal=" + nm.optInt("id")))
            }
        }

        // water row
        Common.rowIcon(rv, R.id.today_water_icbg, R.id.today_water_ic, d.color(R.color.twv_w_water_bg), d.color(R.color.twv_w_water))
        val w = food.optJSONObject("water") ?: JSONObject()
        rv.setTextViewText(R.id.today_water_name, "Water")
        if (w.optBoolean("assigned")) {
            val ml = w.optInt("ml"); val goal = w.optInt("goal_ml", 3000).coerceAtLeast(1)
            rv.setTextViewText(R.id.today_water_sub, WidgetData.litres(ml) + " of " + WidgetData.litres(goal))
            rv.setTextViewText(R.id.today_water_em, "")
            rv.setViewVisibility(R.id.today_water_bar, View.VISIBLE)
            rv.setImageViewBitmap(R.id.today_water_bar, WidgetData.bar(ctx, 54, 5, ml.toFloat() / goal,
                if (ml >= goal) d.color(R.color.twv_w_ok_solid) else accent, d.color(R.color.twv_w_line)))
            rv.setOnClickPendingIntent(R.id.today_water, WidgetData.waterPopup(ctx))
        } else {
            rv.setTextViewText(R.id.today_water_sub, "Water not assigned")
            rv.setViewVisibility(R.id.today_water_bar, View.GONE)
            rv.setOnClickPendingIntent(R.id.today_water, WidgetData.open(ctx, "/food"))
        }

        // check-in row
        val ci = day.optJSONObject("checkin")
        if (ci == null) {
            rv.setViewVisibility(R.id.today_ci, View.INVISIBLE)
        } else {
            rv.setViewVisibility(R.id.today_ci, View.VISIBLE)
            Common.rowIcon(rv, R.id.today_ci_icbg, R.id.today_ci_ic, d.color(R.color.twv_w_warn_bg), d.color(R.color.twv_w_warn))
            rv.setTextViewText(R.id.today_ci_name, ci.optString("title"))
            val q = if (ci.isNull("questions")) "" else ci.optInt("questions").let { if (it == 1) "1 question" else "$it questions" }
            rv.setTextViewText(R.id.today_ci_sub, q)
            val sent = ci.optString("status") == "sent"
            rv.setTextViewText(R.id.today_ci_em, when (ci.optString("status")) { "sent" -> "Sent ✓"; "late" -> "Late"; else -> "Due today" })
            rv.setTextColor(R.id.today_ci_em, d.color(if (sent) R.color.twv_w_ok else R.color.twv_w_warn))
            rv.setOnClickPendingIntent(R.id.today_ci, WidgetData.open(ctx, "/checkins"))
        }
        return rv
    }
}
