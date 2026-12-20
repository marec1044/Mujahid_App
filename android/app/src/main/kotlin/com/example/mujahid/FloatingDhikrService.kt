package com.example.mujahid

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.text.SpannableString
import android.text.Spanned
import android.text.style.TypefaceSpan
import android.util.Log
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

class FloatingDhikrService : Service() {
    private data class DhikrItem(val category: String, val text: String)

    private val hafsTypeface: Typeface by lazy(LazyThreadSafetyMode.NONE) {
        runCatching {
            Typeface.createFromAsset(applicationContext.assets, UTHMANI_FONT_ASSET)
        }.getOrElse { error ->
            Log.e(TAG, "Could not load the Hafs font for floating adhkar", error)
            Typeface.create("serif", Typeface.NORMAL)
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var window: View? = null
    private var textView: TextView? = null
    private var items: List<DhikrItem> = emptyList()
    private var index = 0
    private var cycleDurationMillis = 60 * 60_000L
    private var touchStartX = 0f
    private var touchStartY = 0f
    private var windowStartX = 0
    private var windowStartY = 0
    private var lastTapAtMillis = 0L
    private var lastTapX = 0f
    private var lastTapY = 0f

    private val hideOverlayTick = Runnable { hideOverlayWindow() }

    private val nextItemTick = object : Runnable {
        override fun run() {
            showNextItem()
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        isActive = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            closeOverlay()
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_SETTINGS_CHANGED) {
            val enabled = intent.getBooleanExtra(EXTRA_GENERAL_ENABLED, false)
            cycleDurationMillis = intent.getIntExtra(EXTRA_INTERVAL_MINUTES, 60)
                .coerceIn(5, 360) * 60_000L
            if (!enabled) {
                closeOverlay()
                stopSelf()
            } else {
                showItem(animate = false)
            }
            return START_NOT_STICKY
        }
        if (!SettingsAccess.canDrawOverlays(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        val schedulePrefs = getSharedPreferences("adhkar_native_schedule", MODE_PRIVATE)
        if (!schedulePrefs.getBoolean("generalEnabled", false)) {
            stopSelf()
            return START_NOT_STICKY
        }
        cycleDurationMillis = schedulePrefs.getInt("intervalMinutes", 60)
            .coerceIn(5, 360) * 60_000L

        val incomingItems = intent?.getStringArrayListExtra(EXTRA_ITEMS)
        if (!incomingItems.isNullOrEmpty()) {
            items = incomingItems.mapNotNull { encoded ->
                runCatching {
                    val item = JSONObject(encoded)
                    val text = item.optString("text").trim()
                    if (text.isEmpty()) null
                    else DhikrItem(item.optString("category", "أذكار مجاهد"), text)
                }.getOrNull()
            }.shuffled()
            getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                .putString(EXTRA_ITEMS, JSONArray(incomingItems).toString())
                .apply()
        } else if (items.isEmpty()) {
            val saved = getSharedPreferences(PREFS, MODE_PRIVATE)
                .getString(EXTRA_ITEMS, null)
            if (saved != null) {
                val array = JSONArray(saved)
                items = (0 until array.length()).mapNotNull { position ->
                    runCatching {
                        val item = JSONObject(array.getString(position))
                        DhikrItem(item.optString("category"), item.optString("text"))
                    }.getOrNull()?.takeIf { it.text.isNotBlank() }
                }.shuffled()
            }
        }
        if (items.isEmpty()) {
            items = listOf(DhikrItem("أذكار مجاهد", "سبحان الله وبحمده"))
        }

        startForeground(NOTIFICATION_ID, foregroundNotification())
        if (window == null) showOverlay()
        showItem(animate = false)
        return START_STICKY
    }

    private fun showOverlay() {
        val wm = windowManager ?: return
        val density = resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(9), dp(8), dp(9))
            background = roundedBackground()
            elevation = dp(10).toFloat()
            alpha = 0f
            translationX = dp(12).toFloat()
        }

        val closeButton = iconButton(
            android.R.drawable.ic_menu_close_clear_cancel,
            "إغلاق الذكر",
            36,
        )
        closeButton.setOnClickListener {
            closeOverlay()
            stopSelf()
        }
        root.addView(closeButton)

        textView = TextView(this).apply {
            gravity = Gravity.CENTER
            textDirection = View.TEXT_DIRECTION_RTL
            textAlignment = View.TEXT_ALIGNMENT_CENTER
            textLocale = Locale.forLanguageTag("ar")
            textSize = 18f
            setTextColor(WHITE)
            typeface = hafsTypeface
            setLineSpacing(dp(8).toFloat(), 1.28f)
            includeFontPadding = true
        }
        root.addView(
            textView,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = dp(8)
                marginEnd = dp(4)
            },
        )

        val width = min((resources.displayMetrics.widthPixels * 0.78f).toInt(), dp(340))
        val layoutParams = WindowManager.LayoutParams(
            width,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(8)
            y = dp(112)
        }

        textView?.setOnTouchListener { _, event -> dragWindow(event, layoutParams) }
        wm.addView(root, layoutParams)
        window = root
        root.animate()
            .alpha(1f)
            .translationX(0f)
            .setDuration(260)
            .setInterpolator(DecelerateInterpolator(1.7f))
            .start()
    }

    private fun dragWindow(event: MotionEvent, layoutParams: WindowManager.LayoutParams): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                touchStartX = event.rawX
                touchStartY = event.rawY
                windowStartX = layoutParams.x
                windowStartY = layoutParams.y
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val wm = windowManager ?: return false
                val view = window ?: return false
                val maxY = resources.displayMetrics.heightPixels - view.height
                layoutParams.x = windowStartX - (event.rawX - touchStartX).toInt()
                layoutParams.y = (windowStartY + (event.rawY - touchStartY).toInt())
                    .coerceIn(0, max(0, maxY))
                runCatching { wm.updateViewLayout(view, layoutParams) }
                return true
            }
            MotionEvent.ACTION_UP -> {
                val density = resources.displayMetrics.density
                val movedX = event.rawX - touchStartX
                val movedY = event.rawY - touchStartY
                val isTap = movedX * movedX + movedY * movedY < (12 * density) * (12 * density)
                if (isTap) {
                    val elapsed = event.eventTime - lastTapAtMillis
                    val tapGapX = event.rawX - lastTapX
                    val tapGapY = event.rawY - lastTapY
                    val isDoubleTap = elapsed in 1..350 &&
                        tapGapX * tapGapX + tapGapY * tapGapY < (48 * density) * (48 * density)
                    if (isDoubleTap) {
                        handler.removeCallbacks(hideOverlayTick)
                        hideOverlayWindow()
                        lastTapAtMillis = 0L
                    } else {
                        lastTapAtMillis = event.eventTime
                        lastTapX = event.rawX
                        lastTapY = event.rawY
                    }
                } else {
                    lastTapAtMillis = 0L
                }
                return true
            }
            MotionEvent.ACTION_CANCEL -> {
                lastTapAtMillis = 0L
                return true
            }
        }
        return false
    }

    private fun showNextItem() {
        index = (index + 1) % items.size
        showItem(animate = true)
    }

    private fun showItem(animate: Boolean) {
        if (items.isEmpty()) return
        if (window == null) showOverlay()
        val item = items[index % items.size]
        val update = { textView?.text = formatDhikrText(item.text) }
        val currentText = textView
        if (animate && currentText != null) {
            currentText.animate().alpha(0f).setDuration(160).withEndAction {
                update()
                currentText.animate().alpha(1f).setDuration(260).start()
            }.start()
        } else {
            update()
        }
        handler.removeCallbacks(hideOverlayTick)
        handler.postDelayed(hideOverlayTick, ITEM_DISPLAY_DURATION_MILLIS)
        handler.removeCallbacks(nextItemTick)
        handler.postDelayed(nextItemTick, cycleDurationMillis)
    }

    private fun iconButton(icon: Int, description: String, size: Int): ImageButton {
        val density = resources.displayMetrics.density
        val buttonSize = (size * density).toInt()
        return ImageButton(this).apply {
            contentDescription = description
            setImageResource(icon)
            imageTintList = android.content.res.ColorStateList.valueOf(WHITE)
            background = roundedBackground(GREEN_BUTTON, buttonSize / 2)
            scaleType = android.widget.ImageView.ScaleType.CENTER_INSIDE
            setPadding(buttonSize / 4, buttonSize / 4, buttonSize / 4, buttonSize / 4)
            layoutParams = LinearLayout.LayoutParams(buttonSize, buttonSize).apply {
                marginStart = (4 * density).toInt()
            }
        }
    }

    private fun roundedBackground(
        color: Int = PRIMARY_GREEN,
        radius: Int = (20 * resources.displayMetrics.density).toInt(),
    ) = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = radius.toFloat()
        setColor(color)
        setStroke((resources.displayMetrics.density).toInt().coerceAtLeast(1), GREEN_BORDER)
    }

    private fun formatDhikrText(text: String): CharSequence {
        val normalized = text
            .replace('\u06DF', '\u0652')
            .replace('\u00A0', ' ')
        val collapsed = PUNCTUATION_SPACING.replace(normalized) { match ->
            match.groupValues[1]
        }.trim()
        // Hafs is a Quranic font: it draws the Arabic comma and semicolon as
        // rosette markers (the same shape as an ayah end). Draw those two
        // characters with the system font while the rest keeps Hafs.
        val styled = SpannableString(collapsed)
        for (match in UI_PUNCTUATION.findAll(collapsed)) {
            styled.setSpan(
                TypefaceSpan("sans-serif"),
                match.range.first,
                match.range.last + 1,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
        return styled
    }

    private fun foregroundNotification(): Notification {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "الأذكار العائمة", NotificationManager.IMPORTANCE_MIN).apply {
                    description = "إبقاء بطاقة الأذكار العائمة ظاهرة"
                    setShowBadge(false)
                },
            )
        }
        val stopIntent = PendingIntent.getService(
            this,
            9201,
            Intent(this, FloatingDhikrService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_mujahid)
            .setContentTitle("أذكار مجاهد العائمة")
            .setContentText("تذكيرك بالذكر ظاهر على الشاشة")
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setOngoing(true)
            .setSilent(true)
            .addAction(0, "إيقاف", stopIntent)
            .build()
    }

    private fun closeOverlay() {
        handler.removeCallbacksAndMessages(null)
        hideOverlayWindow()
        isActive = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun hideOverlayWindow() {
        val view = window
        if (view != null) runCatching { windowManager?.removeView(view) }
        window = null
        textView = null
    }

    override fun onDestroy() {
        closeOverlay()
        isActive = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val ACTION_START = "com.example.mujahid.action.START_FLOATING_DHIKR"
        const val ACTION_STOP = "com.example.mujahid.action.STOP_FLOATING_DHIKR"
        const val EXTRA_ITEMS = "floatingDhikrItems"
        private const val CHANNEL_ID = "floating_dhikr"
        private const val NOTIFICATION_ID = 9201
        private const val PREFS = "floating_adhkar"
        private const val EXTRA_GENERAL_ENABLED = "generalEnabled"
        private const val EXTRA_INTERVAL_MINUTES = "intervalMinutes"
        private const val ACTION_SETTINGS_CHANGED = "com.example.mujahid.action.UPDATE_FLOATING_DHIKR_SETTINGS"
        private const val ITEM_DISPLAY_DURATION_MILLIS = 15_000L
        private const val TAG = "FloatingDhikrService"
        private const val UTHMANI_FONT_ASSET =
            "flutter_assets/assets/fonts/KFGQPC-Hafs-V30.ttf"
        private val PUNCTUATION_SPACING = Regex("\\s+([،؛:,.!?؟۔ۖۗۘۙۚۛۜ۞۩۝])")
        private val UI_PUNCTUATION = Regex("[،؛]")
        private var isActive = false

        fun isRunning(): Boolean = isActive

        fun syncGeneralSchedule(context: Context, enabled: Boolean, intervalMinutes: Int) {
            if (!isActive) return
            val update = Intent(context, FloatingDhikrService::class.java).apply {
                action = ACTION_SETTINGS_CHANGED
                putExtra(EXTRA_GENERAL_ENABLED, enabled)
                putExtra(EXTRA_INTERVAL_MINUTES, intervalMinutes)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(update)
            } else {
                context.startService(update)
            }
        }
    }
}

object SettingsAccess {
    fun canDrawOverlays(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            android.provider.Settings.canDrawOverlays(context)
}

private const val PRIMARY_GREEN = 0xFF0B4B4A.toInt()
private const val GREEN_BUTTON = 0xFF28605E.toInt()
private const val GREEN_BORDER = 0xFF2D7772.toInt()
private const val WHITE = 0xFFFFFFFF.toInt()
