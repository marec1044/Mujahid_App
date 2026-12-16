package com.example.mujahid

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        PrayerNextNotification.update(context)
        if (!intent.getBooleanExtra(EXTRA_ADHAN_ENABLED, false)) return
        val volume = intent.getIntExtra(EXTRA_VOLUME, 100).coerceIn(0, 100)
        val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
        if (volume == 0) {
            PrayerPlaybackService.showSilentPrayerNotification(context, prayerName)
            return
        }
        val serviceIntent = Intent(context, PrayerPlaybackService::class.java).apply {
            putExtras(intent.extras ?: android.os.Bundle())
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }
    }

    companion object {
        const val EXTRA_PRAYER_INDEX = "prayerIndex"
        const val EXTRA_PRAYER_NAME = "prayerName"
        const val EXTRA_PRAYER_TIME = "prayerTime"
        const val EXTRA_ADHAN_ENABLED = "adhanEnabled"
        const val EXTRA_VOLUME = "volumePercent"
        const val EXTRA_MUADHDHIN_ID = "muadhdhinId"
    }
}
