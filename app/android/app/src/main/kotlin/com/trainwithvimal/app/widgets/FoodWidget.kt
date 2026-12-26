package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

/** Food widget 4×2 (D-125): calories ring (plan + off plan), protein / carbs / fat left, next meal, Mark as eaten. */
class FoodWidget : HomeWidgetProvider() {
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
        val rv = RemoteViews(ctx.packageName, R.layout.twv_widget_food)
        val accent = d.accent()
        rv.setInt(R.id.food_hd_ic, "setColorFilter", d.color(R.color.twv_w_text2))
        if (!d.signedIn) {
            WidgetData.signedOut(ctx, rv, R.id.food_main, R.id.food_signin, R.id.food_signin_btn_bg, R.id.food_signin_btn_ic,
                R.id.food_signin_btn_tx, R.id.food_signin_btn, R.id.food_root, accent)
            return rv
        }
        Common.updated(rv, R.id.food_upd, d, R.id.food_hd_right)
        rv.setOnClickPendingIntent(R.id.food_root, WidgetData.open(ctx, "/food"))
        val day = d.day
        val f = day?.optJSONObject("food")
        rv.setTextViewText(R.id.food_hd_right, "")
        if (f == null || !f.optBoolean("has_plan")) {
            val starts = day?.optJSONObject("package_starts")
            val (t, s) = if (f == null) "Open the app to update" to "Your day shows here once the phone is online." else Common.noPlan(starts)
            Common.empty(ctx, rv, R.id.food_body, R.id.food_empty, R.id.food_empty_t, R.id.food_empty_s, R.id.food_empty_btn,
                R.id.food_empty_btn_bg, R.id.food_empty_btn_ic, R.id.food_empty_btn_tx, t, s, if (starts != null) "/package" else null, accent)
            return rv
        }
        rv.setViewVisibility(R.id.food_body, View.VISIBLE)
        rv.setViewVisibility(R.id.food_empty, View.GONE)
        val target = f.optInt("kcal_target")
        rv.setTextViewText(R.id.food_hd_right, if (target > 0) WidgetData.kcal(target) + " kcal plan" else "")
        rv.setTextColor(R.id.food_hd_right, accent)
        val eaten = f.optInt("kcal_eaten")
        val off = f.optInt("kcal_off_plan").coerceAtMost(eaten)
        val t = target.coerceAtLeast(1).toFloat()
        rv.setTextViewText(R.id.food_left, WidgetData.kcal(f.optInt("kcal_left")))
        rv.setImageViewBitmap(R.id.food_ring, WidgetData.ring(ctx, 60, d.color(R.color.twv_w_line),
            listOf((eaten - off) / t to accent, off / t to d.color(R.color.twv_w_amber))))
        macro(ctx, d, rv, f.optJSONObject("protein"), R.id.food_p, R.id.food_p_bar, accent)
        macro(ctx, d, rv, f.optJSONObject("carbs"), R.id.food_c, R.id.food_c_bar, d.color(R.color.twv_w_amber))
        macro(ctx, d, rv, f.optJSONObject("fat"), R.id.food_f, R.id.food_f_bar, d.color(R.color.twv_w_violet))

        val nm = f.optJSONObject("next_meal")
        rv.setInt(R.id.food_next_ic, "setColorFilter", d.color(R.color.twv_w_ok))
        if (nm == null) {
            rv.setViewVisibility(R.id.food_eat, View.GONE)
            rv.setViewVisibility(R.id.food_next_ic, if (f.optBoolean("all_logged")) View.VISIBLE else View.GONE)
            rv.setTextViewText(R.id.food_next_t, if (f.optBoolean("all_logged")) "All meals logged for today" else "No meals today")
            rv.setTextViewText(R.id.food_next_s, "")
            rv.setViewVisibility(R.id.food_next_s, View.GONE)
        } else {
            val id = nm.optInt("id")
            rv.setViewVisibility(R.id.food_next_ic, View.GONE)
            rv.setViewVisibility(R.id.food_next_s, View.VISIBLE)
            rv.setTextViewText(R.id.food_next_t, (if (nm.optString("pill") == "to_log") "To log · " else "Up next · ") +
                nm.optString("name") + " · " + WidgetData.time(nm.optString("time")))
            rv.setTextViewText(R.id.food_next_s, listOf(nm.optString("foods"), WidgetData.kcal(nm.optInt("kcal")) + " kcal")
                .filter { it.isNotEmpty() }.joinToString(" · "))
            rv.setViewVisibility(R.id.food_eat, View.VISIBLE)
            WidgetData.tintButton(rv, R.id.food_eat, R.id.food_eat_bg, R.id.food_eat_ic, R.id.food_eat_tx, accent, false)
            rv.setOnClickPendingIntent(R.id.food_next, WidgetData.open(ctx, "/food?meal=$id"))
            rv.setOnClickPendingIntent(R.id.food_eat, WidgetData.open(ctx, "/food?meal=$id&eat=1"))
        }
        return rv
    }

    /** "62 g left" and a bar of what was eaten of the target. */
    private fun macro(ctx: Context, d: WidgetData, rv: RemoteViews, m: JSONObject?, text: Int, bar: Int, color: Int) {
        val target = m?.optDouble("target", 0.0) ?: 0.0
        val eaten = m?.optDouble("eaten", 0.0) ?: 0.0
        val left = if (m == null || m.isNull("left")) null else m.optInt("left")
        rv.setTextViewText(text, if (left == null) "–" else "$left g left")
        rv.setImageViewBitmap(bar, WidgetData.bar(ctx, 160, 4, if (target > 0) (eaten / target).toFloat() else 0f, color, d.color(R.color.twv_w_line)))
    }
}
