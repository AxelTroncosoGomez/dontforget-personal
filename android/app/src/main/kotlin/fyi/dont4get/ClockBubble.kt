package fyi.dont4get

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.TextView
import kotlin.math.abs

/** Draggable floating pill that shows the running time over other apps. */
class ClockBubble(private val context: Context) {
    private val windows = context.getSystemService(WindowManager::class.java)
    private val prefs = context.getSharedPreferences("d4g_bubble", Context.MODE_PRIVATE)
    private var view: TextView? = null
    private val background = GradientDrawable().apply { cornerRadius = dp(24).toFloat() }

    private val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.START
        x = prefs.getInt("x", dp(16))
        y = prefs.getInt("y", dp(96))
    }

    fun show(lines: List<String>, highlighted: Boolean) {
        if (lines.isEmpty() || !Settings.canDrawOverlays(context)) {
            hide()
            return
        }
        val text = lines.joinToString("\n")
        background.setColor(if (highlighted) ALERT_COLOR else BASE_COLOR)
        val current = view
        if (current != null) {
            if (current.text.toString() != text) {
                current.text = text
            }
            return
        }
        val created = createView()
        created.text = text
        try {
            windows.addView(created, params)
            view = created
        } catch (e: Exception) {
            Log.e("D4G", "could not show the bubble", e)
        }
    }

    fun hide() {
        view?.let { windows.removeView(it) }
        view = null
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun createView(): TextView = TextView(context).apply {
        setTextColor(Color.WHITE)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        fontFeatureSettings = "tnum"
        gravity = Gravity.CENTER
        setPadding(dp(18), dp(11), dp(18), dp(11))
        background = this@ClockBubble.background
        setOnClickListener { context.startActivity(OpenRequest.intent(context, ClockService.SECTION)) }

        val slop = ViewConfiguration.get(context).scaledTouchSlop
        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var dragging = false
        setOnTouchListener { touched, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - touchX
                    val dy = event.rawY - touchY
                    if (dragging || abs(dx) > slop || abs(dy) > slop) {
                        dragging = true
                        moveTo(startX + dx.toInt(), startY + dy.toInt())
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (dragging) {
                        prefs.edit().putInt("x", params.x).putInt("y", params.y).apply()
                    } else {
                        touched.performClick()
                    }
                }
            }
            true
        }
    }

    private fun moveTo(x: Int, y: Int) {
        val current = view ?: return
        val screen = context.resources.displayMetrics
        params.x = x.coerceIn(0, (screen.widthPixels - current.width).coerceAtLeast(0))
        params.y = y.coerceIn(0, (screen.heightPixels - current.height).coerceAtLeast(0))
        windows.updateViewLayout(current, params)
    }

    private fun dp(value: Int): Int =
        (value * context.resources.displayMetrics.density).toInt()

    private companion object {
        val BASE_COLOR = Color.rgb(11, 93, 94)
        val ALERT_COLOR = Color.rgb(179, 38, 30)
    }
}
