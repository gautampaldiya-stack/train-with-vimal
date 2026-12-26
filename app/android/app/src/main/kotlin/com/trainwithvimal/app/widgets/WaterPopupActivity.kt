package com.trainwithvimal.app.widgets

import android.app.Activity
import android.content.res.ColorStateList
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.ImageView
import android.widget.TextView
import android.widget.Toast
import com.trainwithvimal.app.R
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Date
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.roundToInt

/**
 * Log water popup (D-125, board ClientWidgets): the app's Log water sheet over the home screen, without opening the
 * app. ml / L, − / the day's total / + (one glass = 250 ml a tap), tap the amount to type it, Cancel / Save.
 * Save shows the new total on the widgets at once and sends it when the phone is online (WaterSyncWorker).
 */
class WaterPopupActivity : Activity() {
    private lateinit var d: WidgetData
    private var ml = 0
    private var was = 0
    private var goal = 3000
    private var inL = false
    private var glass = 250
    private var saving = false
    private lateinit var value: EditText
    private var typing = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        d = WidgetData(this)
        val w = d.day?.optJSONObject("food")?.optJSONObject("water")
        if (!d.signedIn || d.key == null || w == null || !w.optBoolean("assigned")) {
            // nothing to log here: open the app instead (sign in, or the day is not loaded yet)
            try { WidgetData.open(this, "/food?water=1").send() } catch (_: Exception) {}
            finish()
            return
        }
        setContentView(R.layout.twv_water_sheet)
        ml = w.optInt("ml"); was = ml
        goal = w.optInt("goal_ml", 3000).coerceAtLeast(250)
        glass = d.root?.optInt("glass_ml", 250)?.takeIf { it > 0 } ?: 250
        inL = HomeWidgetPlugin.getData(this).getString("twv_water_l", "0") == "1"
        val accent = d.accent()

        findViewById<TextView>(R.id.ws_sub).text = "Target ${WidgetData.litres(goal)} · set by your coach"
        findViewById<View>(R.id.ws_back).setOnClickListener { finish() }
        findViewById<View>(R.id.ws_cancel).setOnClickListener { finish() }
        (findViewById<View>(R.id.ws_save).background.mutate() as? GradientDrawable)?.setColor(accent)
        findViewById<View>(R.id.ws_save).setOnClickListener { save() }
        findViewById<ImageView>(R.id.ws_minus).apply {
            imageTintList = ColorStateList.valueOf(d.color(R.color.twv_w_text))
            setOnClickListener { step(-glass) }
        }
        findViewById<ImageView>(R.id.ws_plus).apply {
            imageTintList = ColorStateList.valueOf(d.color(R.color.twv_w_text))
            setOnClickListener { step(glass) }
        }
        findViewById<View>(R.id.ws_ml).setOnClickListener { unit(false) }
        findViewById<View>(R.id.ws_l).setOnClickListener { unit(true) }
        value = findViewById(R.id.ws_val)
        value.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun afterTextChanged(s: Editable?) {
                if (typing) return
                val v = s?.toString()?.replace(",", ".")?.toDoubleOrNull() ?: 0.0
                ml = (if (inL) v * 1000 else v).roundToInt().coerceIn(0, 10_000)
                lines()
            }
        })
        value.setOnEditorActionListener { _, id, _ ->
            if (id == EditorInfo.IME_ACTION_DONE) { hideKeyboard(); show(); true } else false
        }
        show()
    }

    private fun step(by: Int) {
        ml = (ml + by).coerceIn(0, 10_000)
        hideKeyboard()
        show()
    }

    private fun unit(l: Boolean) {
        inL = l
        HomeWidgetPlugin.getData(this).edit().putString("twv_water_l", if (l) "1" else "0").apply()
        show()
    }

    private fun fmt(): String = if (inL) {
        val l = ml / 1000.0
        if (ml % 1000 == 0) "%.0f".format(Locale.US, l) else "%.2f".format(Locale.US, l).trimEnd('0').trimEnd('.')
    } else ml.toString()

    private fun show() {
        typing = true
        value.setText(fmt())
        value.inputType = if (inL) InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL else InputType.TYPE_CLASS_NUMBER
        typing = false
        findViewById<TextView>(R.id.ws_unit).text = if (inL) "L" else "ml"
        val on = d.color(R.color.twv_w_text); val off = d.color(R.color.twv_w_muted)
        findViewById<TextView>(R.id.ws_ml).apply {
            setBackgroundResource(if (inL) 0 else R.drawable.twv_w_seg_on); setTextColor(if (inL) off else on)
        }
        findViewById<TextView>(R.id.ws_l).apply {
            setBackgroundResource(if (inL) R.drawable.twv_w_seg_on else 0); setTextColor(if (inL) on else off)
        }
        findViewById<TextView>(R.id.ws_hint).text =
            if (inL) "One glass = ${glass / 1000.0} L. Tap the amount to type it." else "One glass = $glass ml. Tap the amount to type it."
        lines()
    }

    private fun glasses(n: Int) = if (n == 1) "1 glass" else "$n glasses"

    private fun lines() {
        val left = goal - ml
        findViewById<TextView>(R.id.ws_line).text = if (ml >= goal) "Goal complete · ${glasses((ml.toDouble() / glass).roundToInt())}"
            else "${WidgetData.litres(left)} to go · ${glasses(ceil(left.toDouble() / glass).toInt())} more"
    }

    /** One tap = one save (a second tap while it saves does nothing). */
    private fun save() {
        if (saving) return
        saving = true
        hideKeyboard()
        val today = WidgetData.isoDay(Date())
        // the widgets show the new total at once, before the server has it
        d.root?.let { root ->
            val days = root.optJSONArray("days")
            if (days != null) for (i in 0 until days.length()) {
                val day = days.getJSONObject(i)
                if (day.optString("date") == today) day.optJSONObject("food")?.optJSONObject("water")?.put("ml", ml)
            }
            d.saveRoot(root)
        }
        WaterSyncWorker.enqueue(this, ml, today)
        WidgetData.redrawAll(this)
        val msg = when {
            ml >= goal && was < goal -> "Water goal complete! ${WidgetData.litres(ml)} today"
            ml >= goal -> "${WidgetData.litres(ml)} logged today · Goal complete"
            else -> "${WidgetData.litres(ml)} logged today · ${WidgetData.litres(goal - ml)} to go"
        }
        Toast.makeText(applicationContext, msg, Toast.LENGTH_SHORT).show()
        finish()
    }

    private fun hideKeyboard() {
        (getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager)?.hideSoftInputFromWindow(value.windowToken, 0)
        value.clearFocus()
    }
}
