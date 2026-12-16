package com.example.mujahid

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

internal object PrayerAlarmScheduler {
    private const val PREFS = "prayer_alarm_schedule"
    private const val TIMES_KEY = "times"
    private const val ENABLED_KEY = "enabled"
    private const val VOLUME_KEY = "volume"
    private const val VOICES_KEY = "voices"
    private const val DAYS_KEY = "days"
    private const val BASE_REQUEST_CODE = 71000
    private const val MAX_SCHEDULED_DAYS = 30
    private const val ACTION_ALARM = "com.example.mujahid.PRAYER_ALARM"
    private val prayerNames = listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")
    private val timeIndices = listOf(0, 2, 3, 4, 5)

    fun schedule(
        context: Context,
        prayerTimesByDay: List<List<Long>>,
        enabledPrayers: List<Boolean>,
        volumePercent: Int,
        muadhdhinIdsByPrayer: List<String>,
    ) {
        cancel(context, clearSavedSchedule = false)
        val days = prayerTimesByDay.take(MAX_SCHEDULED_DAYS)
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        preferences.edit()
            .putString(TIMES_KEY, encodeTimes(days))
            .putString(ENABLED_KEY, JSONArray(enabledPrayers).toString())
            .putInt(VOLUME_KEY, volumePercent.coerceIn(0, 100))
            .putString(VOICES_KEY, JSONArray(muadhdhinIdsByPrayer).toString())
            .putInt(DAYS_KEY, days.size)
            .apply()
        scheduleSaved(context, days, enabledPrayers, volumePercent, muadhdhinIdsByPrayer)
        PrayerNextNotification.update(context)
    }

    fun cancel(context: Context, clearSavedSchedule: Boolean) {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val days = preferences.getInt(DAYS_KEY, MAX_SCHEDULED_DAYS)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (day in 0 until maxOf(days, MAX_SCHEDULED_DAYS)) {
            for (prayer in prayerNames.indices) {
                val pendingIntent = pendingIntent(context, day, prayer) ?: continue
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }
        if (clearSavedSchedule) {
            preferences.edit().clear().apply()
            PrayerNextNotification.cancel(context)
        }
    }

    fun restore(context: Context) {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val rawTimes = preferences.getString(TIMES_KEY, null) ?: return
        val days = decodeTimes(rawTimes)
        val enabled = decodeBooleans(preferences.getString(ENABLED_KEY, null))
        val voices = decodeStrings(preferences.getString(VOICES_KEY, null))
        cancel(context, clearSavedSchedule = false)
        scheduleSaved(
            context = context,
            prayerTimesByDay = days,
            enabledPrayers = enabled,
            volumePercent = preferences.getInt(VOLUME_KEY, 100),
            muadhdhinIdsByPrayer = voices,
        )
        PrayerNextNotification.update(context)
    }

    private fun scheduleSaved(
        context: Context,
        prayerTimesByDay: List<List<Long>>,
        enabledPrayers: List<Boolean>,
        volumePercent: Int,
        muadhdhinIdsByPrayer: List<String>,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        prayerTimesByDay.forEachIndexed dayLoop@{ dayIndex, times ->
            timeIndices.forEachIndexed prayerLoop@{ prayerIndex, timeIndex ->
                val atMillis = times.getOrNull(timeIndex) ?: return@prayerLoop
                if (atMillis <= now) return@prayerLoop
                val intent = alarmIntent(
                    context = context,
                    dayIndex = dayIndex,
                    prayerIndex = prayerIndex,
                    atMillis = atMillis,
                    enabled = enabledPrayers.getOrNull(prayerIndex) == true,
                    volumePercent = volumePercent,
                    voiceId = muadhdhinIdsByPrayer.getOrNull(prayerIndex) ?: "attached",
                )
                val pendingIntent =
                    pendingIntent(context, dayIndex, prayerIndex, intent)
                        ?: return@prayerLoop
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    !alarmManager.canScheduleExactAlarms()
                ) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        atMillis,
                        pendingIntent,
                    )
                } else {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        atMillis,
                        pendingIntent,
                    )
                }
            }
        }
    }

    private fun alarmIntent(
        context: Context,
        dayIndex: Int,
        prayerIndex: Int,
        atMillis: Long,
        enabled: Boolean,
        volumePercent: Int,
        voiceId: String,
    ) = Intent(context, PrayerAlarmReceiver::class.java).apply {
        action = "$ACTION_ALARM.$dayIndex.$prayerIndex"
        putExtra(PrayerAlarmReceiver.EXTRA_PRAYER_INDEX, prayerIndex)
        putExtra(PrayerAlarmReceiver.EXTRA_PRAYER_NAME, prayerNames[prayerIndex])
        putExtra(PrayerAlarmReceiver.EXTRA_PRAYER_TIME, atMillis)
        putExtra(PrayerAlarmReceiver.EXTRA_ADHAN_ENABLED, enabled)
        putExtra(PrayerAlarmReceiver.EXTRA_VOLUME, volumePercent.coerceIn(0, 100))
        putExtra(PrayerAlarmReceiver.EXTRA_MUADHDHIN_ID, voiceId)
    }

    private fun pendingIntent(
        context: Context,
        dayIndex: Int,
        prayerIndex: Int,
        intent: Intent? = null,
    ): PendingIntent? {
        val requestCode = BASE_REQUEST_CODE + dayIndex * prayerNames.size + prayerIndex
        val alarmIntent = intent ?: Intent(context, PrayerAlarmReceiver::class.java).apply {
            action = "$ACTION_ALARM.$dayIndex.$prayerIndex"
        }
        val flags = if (intent == null) {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, requestCode, alarmIntent, flags)
    }

    private fun encodeTimes(days: List<List<Long>>): String {
        val encoded = JSONArray()
        days.forEach { day -> encoded.put(JSONArray(day)) }
        return encoded.toString()
    }

    private fun decodeTimes(raw: String): List<List<Long>> {
        val encoded = JSONArray(raw)
        return List(encoded.length()) { dayIndex ->
            val day = encoded.getJSONArray(dayIndex)
            List(day.length()) { timeIndex -> day.getLong(timeIndex) }
        }
    }

    private fun decodeBooleans(raw: String?): List<Boolean> {
        if (raw == null) return List(prayerNames.size) { false }
        val array = JSONArray(raw)
        return List(prayerNames.size) { array.optBoolean(it, false) }
    }

    private fun decodeStrings(raw: String?): List<String> {
        if (raw == null) return List(prayerNames.size) { "attached" }
        val array = JSONArray(raw)
        return List(prayerNames.size) { array.optString(it, "attached") }
    }
}
