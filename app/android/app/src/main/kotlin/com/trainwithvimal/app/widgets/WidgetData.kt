package com.trainwithvimal.app.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import com.trainwithvimal.app.MainActivity
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Phone home-screen widgets (D-125, board ClientWidgets): the data the app saved (`GET me/widget/`, today and
 * tomorrow), read by the four widgets. Keys: see lib/core/home_widgets/home_widgets_io.dart.
 */
class WidgetData(val ctx: Context) {
    private val prefs = HomeWidgetPlugin.getData(ctx)

    val signedIn: Boolean = prefs.getString("twv_signed", "0") == "1" && prefs.getString("twv_json", null) != null
    val apiBase: String? = prefs.getString("twv_api", null)
    val key: String? = prefs.getString("twv_key", null)
    val root: JSONObject? = try {
        prefs.getString("twv_json", null)?.let { JSONObject(it) }
    } catch (_: Exception) {
        null
    }
    val savedAt: Long = prefs.getString("twv_saved_at", "0")?.toLongOrNull() ?: 0L

    /** Today's entry (the snapshot carries today and tomorrow, so the widget turns over at midnight offline). */
    val day: JSONObject? = root?.optJSONArray("days")?.let { days ->
        val today = isoDay(Date())
        (0 until days.length()).map { days.getJSONObject(it) }.firstOrNull { it.optString("date") == today }
    }

    /** No entry for today (the phone was offline more than a day): the widget says so instead of old numbers. */
    val outOfDate: Boolean get() = signedIn && day == null

    /** The brand colour (Settings → Branding); in the dark the app's dark accent when it is the default blue. */
    fun accent(): Int {
        val raw = root?.optString("accent").orEmpty()
        val c = try { Color.parseColor(raw) } catch (_: Exception) { color(R.color.twv_w_accent) }
        return if (dark() && raw.equals("#2563EB", true)) color(R.color.twv_w_accent) else c
    }

    fun dark(): Boolean = (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

    fun color(id: Int): Int = ctx.getColor(id)

    /** "Updated 10:42" when the data is more than an hour old (phone offline); null when fresh. */
    fun updatedLine(): String? {
        if (savedAt <= 0) return null
        val age = System.currentTimeMillis() - savedAt
        if (age < 60 * 60 * 1000) return null
        val same = isoDay(Date(savedAt)) == isoDay(Date())
        val f = SimpleDateFormat(if (same) "h:mm" else "EEE h:mm", Locale.ENGLISH)
        return "Updated " + f.format(Date(savedAt)).lowercase(Locale.ENGLISH).replaceFirstChar { it.uppercase() }
    }

    /** "Sun, 20 Dec" */
    fun dayLabel(): String = SimpleDateFormat("EEE, d MMM", Locale.ENGLISH).format(Date())

    /** Writes the snapshot back (the Log water popup changes today's water at once, before the server answers). */
    fun saveRoot(j: JSONObject) {
        prefs.edit().putString("twv_json", j.toString()).apply()
    }

    companion object {
        fun isoDay(d: Date): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(d)

        /** Opens the app on [route] (an app page path); the app reads it through home_widget. */
        fun open(ctx: Context, route: String): PendingIntent =
            HomeWidgetLaunchIntent.getActivity(ctx, MainActivity::class.java, Uri.parse("twvwidget://open?route=" + Uri.encode(route)))

        /** Opens the Log water popup over the home screen. */
        fun waterPopup(ctx: Context): PendingIntent {
            val i = Intent(ctx, WaterPopupActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
            return PendingIntent.getActivity(ctx, 7_125, i, flags)
        }

        /** Redraws every TWV widget on the home screen. */
        fun redrawAll(ctx: Context) {
            val m = AppWidgetManager.getInstance(ctx)
            for (cls in listOf(TodayWidget::class.java, WaterWidget::class.java, WorkoutWidget::class.java, FoodWidget::class.java)) {
                val ids = m.getAppWidgetIds(ComponentName(ctx, cls))
                if (ids.isEmpty()) continue
                ctx.sendBroadcast(Intent(ctx, cls).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids))
            }
        }

        fun litres(ml: Int): String {
            val l = ml / 1000.0
            val s = if (ml % 1000 == 0) "%.0f".format(Locale.US, l) else if (ml % 100 == 0) "%.1f".format(Locale.US, l) else "%.2f".format(Locale.US, l)
            return "$s L"
        }

        fun kcal(n: Int): String = String.format(Locale.US, "%,d", n)

        /** "1:30 pm" from "13:30:00". */
        fun time(hms: String): String = try {
            val p = hms.split(":")
            var h = p[0].toInt()
            val m = p[1].toInt()
            val pm = h >= 12
            h %= 12
            if (h == 0) h = 12
            String.format(Locale.US, "%d:%02d %s", h, m, if (pm) "pm" else "am")
        } catch (_: Exception) {
            hms
        }

        /** A ring like the app's (track + up to two coloured arcs from the top), as a picture for the widget. */
        fun ring(ctx: Context, sizeDp: Int, track: Int, parts: List<Pair<Float, Int>>): Bitmap {
            val d = ctx.resources.displayMetrics.density
            val px = (sizeDp * d).roundToInt().coerceAtLeast(1)
            val b = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
            val c = Canvas(b)
            val sw = 8f / 80f * px
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = sw; strokeCap = Paint.Cap.ROUND }
            val r = RectF(sw / 2 + 3f / 80f * px, sw / 2 + 3f / 80f * px, px - sw / 2 - 3f / 80f * px, px - sw / 2 - 3f / 80f * px)
            p.color = track
            c.drawArc(r, 0f, 360f, false, p)
            var start = -90f
            for ((frac, col) in parts) {
                val sweep = 360f * frac.coerceIn(0f, 1f)
                if (sweep <= 0f) continue
                p.color = col
                c.drawArc(r, start, sweep, false, p)
                start += sweep
            }
            return b
        }

        /** A thin rounded bar (macros, water) as a picture. */
        fun bar(ctx: Context, wDp: Int, hDp: Int, frac: Float, fill: Int, track: Int): Bitmap {
            val d = ctx.resources.displayMetrics.density
            val w = (wDp * d).roundToInt().coerceAtLeast(1)
            val h = (hDp * d).roundToInt().coerceAtLeast(1)
            val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(b)
            val p = Paint(Paint.ANTI_ALIAS_FLAG)
            p.color = track
            c.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), h / 2f, h / 2f, p)
            val fw = w * frac.coerceIn(0f, 1f)
            if (fw > 0f) {
                p.color = fill
                c.drawRoundRect(RectF(0f, 0f, fw.coerceAtLeast(h.toFloat()), h.toFloat()), h / 2f, h / 2f, p)
            }
            return b
        }

        /** Colours a filled / outline button: [filled] = white words on the colour, else words in the colour. */
        fun tintButton(rv: RemoteViews, id: Int, bg: Int, ic: Int, tx: Int, color: Int, filled: Boolean) {
            rv.setInt(bg, "setColorFilter", color)
            rv.setInt(ic, "setColorFilter", if (filled) Color.WHITE else color)
            rv.setTextColor(tx, if (filled) Color.WHITE else color)
        }

        /** Signed out / staff / "Keep me logged in" off: the TWV logo and "Sign in to see your day". */
        fun signedOut(ctx: Context, rv: RemoteViews, main: Int, signin: Int, bg: Int, ic: Int, tx: Int, btn: Int, rootId: Int, accent: Int) {
            rv.setViewVisibility(main, android.view.View.GONE)
            rv.setViewVisibility(signin, android.view.View.VISIBLE)
            tintButton(rv, btn, bg, ic, tx, accent, true)
            rv.setOnClickPendingIntent(rootId, open(ctx, "/home"))
            rv.setOnClickPendingIntent(btn, open(ctx, "/home"))
        }
    }
}
