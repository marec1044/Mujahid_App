package com.example.mujahid

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import java.util.Date
import org.json.JSONArray

internal object PrayerNextNotification {
    private const val CHANNEL_ID = "next_prayer_ongoing_v1"
    private const val NOTIFICATION_ID = 73001
    private const val PREFS = "prayer_alarm_schedule"
    private const val TIMES_KEY = "times"
    private val prayerNames = listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")
    private val timeIndices = listOf(0, 2, 3, 4, 5)

    fun update(context: Context) {
        val rawTimes = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(TIMES_KEY, null) ?: return
        val next = findNext(rawTimes, System.currentTimeMillis()) ?: run {
            cancel(context)
            return
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createChannel(manager)
        val target = android.text.format.DateFormat.getTimeFormat(context)
            .format(Date(next.time))
        val builder = notificationBuilder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setLargeIcon(applicationIcon(context))
            .setContentTitle("الصلاة القادمة · ${next.name}")
            .setContentText("موعدها $target")
            .setSubText("مواقيت الصلاة")
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(true)
            .setWhen(next.time)
            .setUsesChronometer(true)
            .setContentIntent(routeIntent(context, "/prayer", 731))
            .addAction(
                android.R.drawable.ic_menu_compass,
                "القبلة",
                routeIntent(context, "/qibla", 732),
            )
            .addAction(
                android.R.drawable.ic_menu_info_details,
                "الأذكار",
                routeIntent(context, "/adhkar", 733),
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder.setChronometerCountDown(true)
        } else {
            builder.setUsesChronometer(false)
            builder.setShowWhen(false)
            builder.setContentText("موعدها $target · الصلاة القادمة ${next.name}")
        }
        try {
            manager.notify(NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Android 13+ may deny notification permission while alarms still run.
        }
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(NOTIFICATION_ID)
    }

    internal fun applicationIcon(context: Context): Bitmap? = runCatching {
        val drawable = context.packageManager.getApplicationIcon(context.packageName)
        val targetSize = (64 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)
        Bitmap.createBitmap(targetSize, targetSize, Bitmap.Config.ARGB_8888).also { bitmap ->
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, targetSize, targetSize)
            drawable.draw(canvas)
        }
    }.getOrNull()

    private fun createChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "الصلاة القادمة",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "عدّاد دائم للصلاة القادمة"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun notificationBuilder(context: Context, channelId: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

    private fun routeIntent(context: Context, route: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(MainActivity.EXTRA_NOTIFICATION_ROUTE, route)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun findNext(rawTimes: String, now: Long): NextPrayerTime? {
        val days = JSONArray(rawTimes)
        for (dayIndex in 0 until days.length()) {
            val times = days.getJSONArray(dayIndex)
            for (prayerIndex in timeIndices.indices) {
                val timeIndex = timeIndices[prayerIndex]
                if (timeIndex >= times.length()) continue
                val time = times.getLong(timeIndex)
                if (time > now) return NextPrayerTime(prayerNames[prayerIndex], time)
            }
        }
        return null
    }

    private data class NextPrayerTime(val name: String, val time: Long)
}
