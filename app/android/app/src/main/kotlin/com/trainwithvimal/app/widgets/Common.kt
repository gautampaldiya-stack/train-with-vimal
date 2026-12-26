package com.trainwithvimal.app.widgets

import android.content.Context
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import com.trainwithvimal.app.R
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Locale

/** Pieces the four widgets share (D-125). Words are Home's words. */
object Common {
    data class Line(val name: String, val sub: String, val em: String, val emColor: Int)

    /** The brand colour at 14 % on the widget ground (row icon backs). */
    fun soft(c: Int): Int = Color.argb(36, Color.red(c), Color.green(c), Color.blue(c))

    fun rowIcon(rv: RemoteViews, bg: Int, ic: Int, back: Int, fore: Int) {
        rv.setInt(bg, "setColorFilter", back)
        rv.setInt(ic, "setColorFilter", fore)
    }

    /** "Updated 10:42" at the end of the header row when the data is old; it takes the place of the header's
     *  right text ([right]: date / kcal plan), so the two never sit on top of each other (Probid 26 Dec). */
    fun updated(rv: RemoteViews, id: Int, d: WidgetData, right: Int = 0) {
        val u = d.updatedLine()
        rv.setViewVisibility(id, if (u == null) View.GONE else View.VISIBLE)
        if (u != null) rv.setTextViewText(id, u)
        if (right != 0) rv.setViewVisibility(right, if (u == null) View.VISIBLE else View.GONE)
    }

    /** "Your plan starts from Mon, 21 Dec" or "No current plan" (Home's no-plan words, D-124). */
    fun noPlan(starts: JSONObject?): Pair<String, String> {
        if (starts == null) return "No current plan" to "Your coach will add your plan soon."
        val date = starts.optString("start_date")
        val label = try {
            SimpleDateFormat("EEE, d MMM", Locale.ENGLISH).format(SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(date)!!)
        } catch (_: Exception) {
            date
        }
        return "Your plan starts from $label" to "Your workouts and meals show here from then."
    }

    /** The no-plan / out-of-date message instead of the rows; [btn] is the outline button (My package) or hidden. */
    fun empty(ctx: Context, rv: RemoteViews, content: Int, box: Int, t: Int, s: Int, btn: Int, bg: Int, ic: Int, tx: Int,
              title: String, sub: String, route: String?, accent: Int) {
        rv.setViewVisibility(content, View.GONE)
        rv.setViewVisibility(box, View.VISIBLE)
        rv.setTextViewText(t, title)
        rv.setTextViewText(s, sub)
        if (route == null) {
            rv.setViewVisibility(btn, View.GONE)
        } else {
            rv.setViewVisibility(btn, View.VISIBLE)
            WidgetData.tintButton(rv, btn, bg, ic, tx, accent, false)
            rv.setOnClickPendingIntent(btn, WidgetData.open(ctx, route))
        }
    }

    /** Workout line on the Today widget: name, "6 exercises", and Not started / In progress / Done ✓ / Rest day. */
    fun workoutLine(d: WidgetData, wk: JSONObject): Line {
        val n = wk.optInt("exercises")
        val ex = if (n == 1) "1 exercise" else "$n exercises"
        return when {
            wk.optBoolean("no_plan") -> Line("Workout", "No workout plan", "", d.color(R.color.twv_w_muted))
            wk.optBoolean("is_rest") -> Line("Rest day", "Rest and recover", "", d.color(R.color.twv_w_muted))
            wk.optBoolean("done") -> Line(wk.optString("name"), ex, "Done ✓", d.color(R.color.twv_w_ok))
            wk.optBoolean("in_progress") -> Line(wk.optString("name"), ex, "In progress", d.accent())
            else -> Line(wk.optString("name").ifEmpty { "Workout" }, ex, "Not started", d.color(R.color.twv_w_muted))
        }
    }
}
