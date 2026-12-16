package com.example.mujahid

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.IBinder

class PrayerPlaybackService : Service() {
    private var player: MediaPlayer? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopPlayback()
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val prayerName = intent?.getStringExtra(PrayerAlarmReceiver.EXTRA_PRAYER_NAME) ?: "الصلاة"
        val volume = (intent?.getIntExtra(PrayerAlarmReceiver.EXTRA_VOLUME, 100) ?: 100)
            .coerceIn(0, 100)
        val muadhdhinId = intent?.getStringExtra(PrayerAlarmReceiver.EXTRA_MUADHDHIN_ID) ?: "attached"
        startAsForeground(prayerName)
        startPlayback(volume, muadhdhinId, startId)
        return START_NOT_STICKY
    }

    private fun startAsForeground(prayerName: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createChannel(manager)
        val stopIntent = Intent(this, PrayerPlaybackService::class.java).apply { action = ACTION_STOP }
        val stopPendingIntent = PendingIntent.getService(
            this,
            STOP_REQUEST_CODE,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = notificationBuilder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setLargeIcon(PrayerNextNotification.applicationIcon(this))
            .setContentTitle("حان وقت صلاة $prayerName")
            .setContentText("جاري تشغيل الأذان")
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(android.R.drawable.ic_media_pause, "إيقاف", stopPendingIntent)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun startPlayback(volumePercent: Int, muadhdhinId: String, startId: Int) {
        stopPlayback()
        val rawId = when (muadhdhinId) {
            "attached" -> R.raw.adhan
            "mishary" -> R.raw.adhan_mishary
            "abdulbasit" -> R.raw.adhan_abdulbasit
            "nasser" -> R.raw.adhan_nasser
            else -> R.raw.adhan
        }
        val uri = Uri.parse("android.resource://$packageName/$rawId")
        try {
            player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                setDataSource(this@PrayerPlaybackService, uri)
                val volume = (volumePercent / 100f).coerceIn(0f, 1f)
                setVolume(volume, volume)
                setOnPreparedListener { mediaPlayer -> mediaPlayer.start() }
                setOnCompletionListener {
                    stopPlayback()
                    removeForegroundNotification()
                    stopSelf(startId)
                }
                setOnErrorListener { _, _, _ ->
                    stopPlayback()
                    removeForegroundNotification()
                    stopSelf(startId)
                    true
                }
                prepareAsync()
            }
        } catch (_: Exception) {
            stopPlayback()
            removeForegroundNotification()
            stopSelf(startId)
        }
    }

    private fun stopPlayback() {
        player?.let { mediaPlayer ->
            runCatching { if (mediaPlayer.isPlaying) mediaPlayer.stop() }
            runCatching {
                mediaPlayer.reset()
                mediaPlayer.release()
            }
        }
        player = null
    }

    override fun onDestroy() {
        stopPlayback()
        removeForegroundNotification()
        super.onDestroy()
    }

    private fun removeForegroundNotification() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun createChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "تشغيل الأذان",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "إشعار تشغيل الأذان في وقته"
                setSound(null, null)
                enableVibration(false)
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

    companion object {
        private const val CHANNEL_ID = "adhan_playback_v1"
        private const val NOTIFICATION_ID = 73002
        private const val STOP_REQUEST_CODE = 73003
        private const val ACTION_STOP = "com.example.mujahid.STOP_ADHAN"

        fun showSilentPrayerNotification(context: Context, prayerName: String) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val id = "adhan_muted_v1"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(id, "تنبيهات الصلاة", NotificationManager.IMPORTANCE_HIGH).apply {
                        setSound(null, null)
                        enableVibration(false)
                    },
                )
            }
            val notification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, id)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setLargeIcon(PrayerNextNotification.applicationIcon(context))
                .setContentTitle("حان وقت صلاة $prayerName")
                .setContentText("صوت الأذان مضبوط على الصامت")
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .build()
            runCatching { manager.notify((prayerName.hashCode() and 0x7fffffff), notification) }
        }
    }
}
