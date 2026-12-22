package com.example.mujahid

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.util.Calendar
import kotlin.random.Random

/** Keeps only three alarms queued. Every delivery schedules its successor. */
internal object AdhkarReminderScheduler {
    private const val PREFS = "adhkar_native_schedule"
    private const val BASE = 73500
    private const val CHANNEL = "adhkar_reminders_v1"
    // Use a new ID so Android replaces the previously created silent channel.
    private const val SALAWAT_CHANNEL = "salawat_audio_reminders_v2"
    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val texts = listOf(
        "سبحان الله وبحمده، سبحان الله العظيم",
        "لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير",
        "سبحان الله، والحمد لله، ولا إله إلا الله، والله أكبر",
        "لا حول ولا قوة إلا بالله",
        "أستغفر الله وأتوب إليه",
        "اللهم صل وسلم على نبينا محمد",
    )

    fun configure(context: Context, values: Map<*, *>) {
        val signature = listOf("enabled", "generalEnabled", "morningTime", "eveningTime", "startTime", "endTime", "intervalMinutes", "salawatEnabled", "salawatIntervalMinutes").joinToString("|") { values[it].toString() }
        if (prefs(context).getString("signature", null) == signature) {
            for (kind in 0..3) scheduleNext(context, kind, preserveDue = true)
            return
        }
        val editor = prefs(context).edit().putString("signature", signature)
        for (key in listOf("enabled", "generalEnabled", "salawatEnabled")) editor.putBoolean(key, values[key] == true)
        for ((key, fallback) in mapOf("morningTime" to "06:30", "eveningTime" to "21:30", "startTime" to "06:00", "endTime" to "22:00")) {
            val value = values[key] as? String ?: fallback
            require(Regex("(?:[01][0-9]|2[0-3]):[0-5][0-9]").matches(value)) { "Invalid $key" }
            editor.putString(key, value)
        }
        val interval = (values["intervalMinutes"] as? Number)?.toInt() ?: 30
        require(interval in listOf(10, 30, 90)) { "Invalid frequency" }
        editor.putInt("intervalMinutes", interval)
        val salawatInterval = (values["salawatIntervalMinutes"] as? Number)?.toInt() ?: 60
        require(salawatInterval in 1..1440) { "Invalid salawat frequency" }
        editor.putInt("salawatIntervalMinutes", salawatInterval)
        check(editor.commit()) { "Could not persist reminder settings" }
        try { restore(context) } catch (error: Exception) {
            prefs(context).edit().remove("signature").commit()
            throw error
        }
    }

    private fun pending(context: Context, kind: Int): PendingIntent = PendingIntent.getBroadcast(
        context, BASE + kind,
        Intent(context, AdhkarReminderReceiver::class.java).setAction("com.example.mujahid.ADHKAR_$kind").putExtra("kind", kind),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun restore(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (kind in 0..3) {
            manager.cancel(pending(context, kind))
            NotificationManagerCompat.from(context).cancel(BASE + kind)
            scheduleNext(context, kind)
        }
    }

    private fun enabled(context: Context, kind: Int) = prefs(context).getBoolean(when (kind) { 2 -> "generalEnabled"; 3 -> "salawatEnabled"; else -> "enabled" }, false)
    private fun minutes(value: String): Int = value.substring(0, 2).toInt() * 60 + value.substring(3).toInt()
    private fun active(context: Context, time: Calendar): Boolean {
        val p = prefs(context)
        val start = minutes(p.getString("startTime", "06:00")!!)
        val end = minutes(p.getString("endTime", "22:00")!!)
        val current = time.get(Calendar.HOUR_OF_DAY) * 60 + time.get(Calendar.MINUTE)
        return AdhkarTimePlanner.active(current, start, end)
    }

    private fun scheduleNext(context: Context, kind: Int, preserveDue: Boolean = false) {
        if (!enabled(context, kind)) return
        val p = prefs(context)
        val now = Calendar.getInstance()
        val savedDue = p.getLong("nextDue$kind", 0)
        val next = if (AdhkarTimePlanner.preserveDue(preserveDue, savedDue, now.timeInMillis)) {
            savedDue
        } else if (kind == 3) {
            Calendar.getInstance().apply {
                timeInMillis = now.timeInMillis
                add(Calendar.MINUTE, p.getInt("salawatIntervalMinutes", 60))
            }.timeInMillis
        } else if (kind == 2) {
            AdhkarTimePlanner.nextGeneral(
                now,
                p.getInt("intervalMinutes", 30),
                minutes(p.getString("startTime", "06:00")!!),
                minutes(p.getString("endTime", "22:00")!!),
            )
        } else {
            val at = minutes(
                p.getString(
                    if (kind == 0) "morningTime" else "eveningTime",
                    if (kind == 0) "06:30" else "21:30",
                )!!,
            )
            AdhkarTimePlanner.nextDaily(now, at)
        }
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending(context, kind))
        check(p.edit().putLong("nextDue$kind", next).commit()) { "Could not persist next reminder" }
    }

    fun deliver(context: Context, kind: Int) {
        if (kind !in 0..3 || !enabled(context, kind)) return
        // Schedule even when permission has been revoked, so regranting can recover.
        scheduleNext(context, kind)
        if (kind == 2 && !active(context, Calendar.getInstance())) return
        val manager = NotificationManagerCompat.from(context)
        if (!manager.areNotificationsEnabled()) return
        val channelId = if (kind == 3) SALAWAT_CHANNEL else CHANNEL
        val audioUri = Uri.parse("android.resource://${context.packageName}/${R.raw.salawat_notification}")
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                if (kind == 3) "تنبيه الصلاة على النبي" else "تذكيرات الأذكار",
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            if (kind == 3) channel.setSound(audioUri, audioAttributes)
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .createNotificationChannel(channel)
        }
        val title = when (kind) {
            0 -> "أذكار الصباح"
            1 -> "أذكار المساء"
            3 -> "صل على محمد ﷺ"
            else -> "ذكر الله"
        }
        val body = if (kind == 3) {
            "صل على محمد ﷺ"
        } else if (kind == 2) {
            val p = prefs(context)
            val previous = p.getInt("lastText", -1)
            val choices = texts.indices.filter { it != previous }
            val selected = choices[Random.nextInt(choices.size)]
            p.edit().putInt("lastText", selected).apply()
            texts[selected]
        } else "حان وقت وردك من $title"
        val route = when (kind) { 0 -> "/adhkar/morning"; 1 -> "/adhkar/evening"; else -> "/adhkar" }
        val tap = PendingIntent.getActivity(context, BASE + kind, Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("adhkarNotificationRoute", route)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_mujahid).setContentTitle(title).setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body)).setAutoCancel(true).setContentIntent(tap)
        if (kind == 3 && Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            builder.setSound(audioUri, AudioManager.STREAM_NOTIFICATION)
        }
        try { manager.notify(BASE + kind, builder.build()) } catch (_: SecurityException) { /* Permission changed during delivery. */ }
    }
}

class AdhkarReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try { AdhkarReminderScheduler.deliver(context, intent.getIntExtra("kind", -1)) }
        catch (error: Exception) { android.util.Log.e("AdhkarReminders", "Delivery failed; retry on next reconciliation", error) }
    }
}

class AdhkarReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try { AdhkarReminderScheduler.restore(context) }
        catch (error: Exception) { android.util.Log.e("AdhkarReminders", "Restore failed; retry on app resume", error) }
    }
}
