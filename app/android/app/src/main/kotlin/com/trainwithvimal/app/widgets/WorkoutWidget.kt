package com.trainwithvimal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Workout widget (D-125). Layouts: small 2×2, tall 2×3+ (list below), wide 4×2 (list beside). 4×2 by default (Probid 25 Dec): name, kind · about how long, sets done, last time, a bar
 * while in progress and up to 6 exercises with their sets done; shrunk to 2×2 it is the small one (name, two lines,
 * Start / Continue). Start workout opens the logger on today's workout, the rest of the widget opens Train.
 */
class WorkoutWidget : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        WidgetRefreshWorker.keepScheduled(context)
        val d = WidgetData(context)
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views(context, d, appWidgetManager, id))
    }

    /** The user resized the widget: pick the layout again. */
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) {
        appWidgetManager.updateAppWidget(appWidgetId, views(context, WidgetData(context), appWidgetManager, appWidgetId))
    }

    /**
     * Android 12+: one RemoteViews per size and the launcher picks the one that fits (phone test 26 Dec: a tall
     * narrow widget got the wide layout and every line was cut). Small 2×2; tall 2×3 / 2×4 = details with the
     * exercise list below; wide 4×2 and more = list beside. Older Android: chosen from the widget's size.
     */
    private fun views(ctx: Context, d: WidgetData, m: AppWidgetManager, id: Int): RemoteViews {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return RemoteViews(mapOf(
                SizeF(110f, 110f) to build(ctx, d, R.layout.twv_widget_workout, 0),
                SizeF(110f, 250f) to build(ctx, d, R.layout.twv_widget_workout_tall, 4),
                SizeF(110f, 330f) to build(ctx, d, R.layout.twv_widget_workout_tall, 6),
                SizeF(250f, 110f) to build(ctx, d, R.layout.twv_widget_workout_big, 6),
            ))
        }
        val o = m.getAppWidgetOptions(id)
        val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        return when {
            w == 0 || w >= 250 -> build(ctx, d, R.layout.twv_widget_workout_big, 6)  // new widget: its default 4×2
            h >= 330 -> build(ctx, d, R.layout.twv_widget_workout_tall, 6)
            h >= 250 -> build(ctx, d, R.layout.twv_widget_workout_tall, 4)
            else -> build(ctx, d, R.layout.twv_widget_workout, 0)
        }
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        WidgetRefreshWorker.stopIfNoWidgets(context)
    }

    private val rowIds = listOf(
        intArrayOf(R.id.wk_e1, R.id.wk_e1_ic, R.id.wk_e1_n, R.id.wk_e1_s),
        intArrayOf(R.id.wk_e2, R.id.wk_e2_ic, R.id.wk_e2_n, R.id.wk_e2_s),
        intArrayOf(R.id.wk_e3, R.id.wk_e3_ic, R.id.wk_e3_n, R.id.wk_e3_s),
        intArrayOf(R.id.wk_e4, R.id.wk_e4_ic, R.id.wk_e4_n, R.id.wk_e4_s),
        intArrayOf(R.id.wk_e5, R.id.wk_e5_ic, R.id.wk_e5_n, R.id.wk_e5_s),
        intArrayOf(R.id.wk_e6, R.id.wk_e6_ic, R.id.wk_e6_n, R.id.wk_e6_s),
    )

    /** [maxRows] = exercise rows that fit (0 = small layout, no list). */
    private fun build(ctx: Context, d: WidgetData, layout: Int, maxRows: Int): RemoteViews {
        val big = layout != R.layout.twv_widget_workout
        val rv = RemoteViews(ctx.packageName, layout)
        val accent = d.accent()
        rv.setInt(R.id.wk_hd_ic, "setColorFilter", d.color(R.color.twv_w_text2))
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
        var list = false  // big: show the exercise column
        var src = wk?.optJSONArray("ex_list")
        var badge: Pair<String, Int>? = null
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
                // big: the next workout fills the empty space (Probid 26 Dec)
                val nx = wk.optJSONObject("next")
                if (big && nx != null) {
                    rv.setViewVisibility(R.id.wk_sets, View.VISIBLE)
                    rv.setTextViewText(R.id.wk_sets, "Next: " + nx.optString("name") + " · " + weekday(nx.optString("date")))
                    src = nx.optJSONArray("ex_list")
                    list = true
                }
            }
            wk.optBoolean("done") -> {
                rv.setTextViewText(R.id.wk_title, wk.optString("name"))
                rv.setTextViewText(R.id.wk_sub, wk.optString("done_line").removePrefix("Done · "))
                rv.setViewVisibility(R.id.wk_done, View.VISIBLE)
                list = true
                badge = "Done ✓" to d.color(R.color.twv_w_ok)
            }
            else -> {
                val going = wk.optBoolean("in_progress")
                val sets = wk.optInt("sets")
                val setsDone = wk.optInt("sets_done")
                val n = wk.optInt("exercises")
                val kind = if (wk.optString("kind") == "cardio") "Cardio" else "Strength"
                val mins = wk.optInt("minutes")
                val head = kind + if (mins > 0) " · ~$mins min" else ""
                val count = (if (n == 1) "1 exercise" else "$n exercises") + if (sets > 0) " · $sets sets" else ""
                val doneLine = "$setsDone of $sets sets done"
                rv.setTextViewText(R.id.wk_title, wk.optString("name").ifEmpty { "Workout" })
                rv.setViewVisibility(R.id.wk_btn, View.VISIBLE)
                rv.setTextViewText(R.id.wk_btn_tx, if (going) (if (big) "Continue" else "Continue workout") else "Start workout")
                WidgetData.tintButton(rv, R.id.wk_btn, R.id.wk_btn_bg, R.id.wk_btn_ic, R.id.wk_btn_tx, accent, true)
                val dayId = if (wk.isNull("day_id")) "" else wk.optString("day_id")
                rv.setOnClickPendingIntent(R.id.wk_btn, WidgetData.open(ctx, if (going) "/train/workout" else "/train/workout?start=$dayId"))
                if (big) {
                    rv.setTextViewText(R.id.wk_sub, head)
                    rv.setViewVisibility(R.id.wk_sets, View.VISIBLE)
                    rv.setTextViewText(R.id.wk_sets, if (going && sets > 0) doneLine else count)
                    lastTime(wk.optJSONObject("last"))?.let {
                        rv.setViewVisibility(R.id.wk_last, View.VISIBLE)
                        rv.setTextViewText(R.id.wk_last, it)
                    }
                    if (going && sets > 0) {
                        rv.setViewVisibility(R.id.wk_bar, View.VISIBLE)
                        rv.setImageViewBitmap(R.id.wk_bar, WidgetData.bar(ctx, 120, 4, setsDone / sets.toFloat(), accent, d.color(R.color.twv_w_line)))
                    }
                    list = true
                    badge = if (going) "In progress" to accent else "Not started" to accent
                } else {
                    rv.setTextViewText(R.id.wk_sub, head + "\n" + if (going && sets > 0) doneLine else count)
                }
            }
        }
        if (big) exercises(ctx, rv, d, wk, src, list, badge, accent, maxRows)
        return rv
    }

    /** "Mon" for "2026-12-28". */
    private fun weekday(iso: String): String = try {
        SimpleDateFormat("EEE", Locale.ENGLISH).format(SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(iso)!!)
    } catch (_: Exception) {
        ""
    }

    /** "Last time: Thu · 48 min" (the same workout day, last finished). */
    private fun lastTime(last: JSONObject?): String? {
        if (last == null) return null
        val day = try {
            SimpleDateFormat("EEE", Locale.ENGLISH).format(SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(last.optString("date"))!!)
        } catch (_: Exception) {
            return null
        }
        val m = last.optInt("minutes")
        return "Last time: $day" + if (m > 0) " · $m min" else ""
    }

    /** Big layout: the exercise column (up to 6 rows; more = "+N more" on the last row) and the header badge. */
    private fun exercises(ctx: Context, rv: RemoteViews, d: WidgetData, wk: JSONObject?, ex: org.json.JSONArray?, show: Boolean,
                          badge: Pair<String, Int>?, accent: Int, maxRows: Int) {
        val on = show && ex != null && ex.length() > 0
        rv.setViewVisibility(R.id.wk_ex, if (on) View.VISIBLE else View.GONE)
        rv.setViewVisibility(R.id.wk_div, if (on) View.VISIBLE else View.GONE)
        // the "Updated …" line sits where the badge is: show one of them
        val upd = d.updatedLine() != null
        rv.setViewVisibility(R.id.wk_badge, if (badge != null && !upd) View.VISIBLE else View.GONE)
        if (badge != null) {
            rv.setTextViewText(R.id.wk_badge, badge.first)
            rv.setTextColor(R.id.wk_badge, badge.second)
        }
        if (!on) return
        val total = ex!!.length()
        val rows = if (total > maxRows) maxRows - 1 else total
        val done = wk!!.optBoolean("done")
        val text2 = d.color(R.color.twv_w_text2)
        val muted = d.color(R.color.twv_w_muted)
        val ok = d.color(R.color.twv_w_ok)
        val okSolid = d.color(R.color.twv_w_ok_solid)
        val line = d.color(R.color.twv_w_line2)
        for ((i, ids) in rowIds.withIndex()) {
            val (row, ic, nm, st) = listOf(ids[0], ids[1], ids[2], ids[3])
            when {
                i < rows -> {
                    val e = ex.getJSONObject(i)
                    val sets = e.optInt("sets")
                    val got = if (done) sets else e.optInt("sets_done")
                    rv.setViewVisibility(row, View.VISIBLE)
                    rv.setViewVisibility(ic, View.VISIBLE)
                    rv.setTextViewText(nm, e.optString("name"))
                    val full = sets > 0 && got >= sets
                    val part = got in 1 until sets
                    rv.setImageViewBitmap(ic, dot(ctx, if (full) 1f else if (part) got / sets.toFloat() else 0f, if (full) okSolid else accent, line))
                    rv.setTextViewText(st, if (got > 0 && !done) "$got/$sets sets" else e.optString("line"))
                    val c = if (full) ok else if (part) accent else muted
                    rv.setTextColor(st, c)
                    rv.setTextColor(nm, if (full) ok else if (part) accent else text2)
                }
                i == maxRows - 1 && total > maxRows -> {
                    rv.setViewVisibility(row, View.VISIBLE)
                    rv.setViewVisibility(ic, View.INVISIBLE)
                    rv.setTextViewText(nm, "+${total - rows} more")
                    rv.setTextColor(nm, muted)
                    rv.setTextViewText(st, "")
                }
                else -> rv.setViewVisibility(row, View.GONE)
            }
        }
    }

    /** Exercise status: empty ring, part ring (sets done) in the brand colour, or a green tick. */
    private fun dot(ctx: Context, frac: Float, color: Int, track: Int): Bitmap {
        val px = (16 * ctx.resources.displayMetrics.density).roundToInt().coerceAtLeast(1)
        val b = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val s = px / 16f
        val r = RectF(0.75f * s, 0.75f * s, px - 0.75f * s, px - 0.75f * s)
        if (frac >= 1f) {
            p.color = color
            c.drawOval(RectF(0f, 0f, px.toFloat(), px.toFloat()), p)
            p.color = Color.WHITE
            p.style = Paint.Style.STROKE
            p.strokeWidth = 1.8f * s
            p.strokeCap = Paint.Cap.ROUND
            p.strokeJoin = Paint.Join.ROUND
            c.drawPath(Path().apply { moveTo(4.8f * s, 8.3f * s); lineTo(7f * s, 10.5f * s); lineTo(11.2f * s, 5.9f * s) }, p)
            return b
        }
        p.style = Paint.Style.STROKE
        p.strokeWidth = 1.5f * s
        p.color = if (frac > 0f) color else track
        c.drawOval(r, p)
        if (frac > 0f) {
            p.style = Paint.Style.FILL
            p.color = color
            c.drawArc(RectF(3f * s, 3f * s, px - 3f * s, px - 3f * s), -90f, 360f * frac, true, p)
        }
        return b
    }
}
