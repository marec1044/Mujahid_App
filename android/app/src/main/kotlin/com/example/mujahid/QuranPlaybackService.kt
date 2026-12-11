package com.example.mujahid

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

class QuranPlaybackService : Service() {
    private var player: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null
    private var requestedSurah = 1
    private var latestStartId = 0
    private val audioManager by lazy { getSystemService(AUDIO_SERVICE) as AudioManager }

    private val audioFocusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> player?.pause()
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> player?.setVolume(.25f, .25f)
            AudioManager.AUDIOFOCUS_GAIN -> player?.let {
                it.setVolume(1f, 1f)
                if (!it.isPlaying) it.start()
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopPlayback()
                return START_NOT_STICKY
            }
            ACTION_PLAY -> {
                requestedSurah = intent.getIntExtra(EXTRA_SURAH, 1).coerceIn(1, 114)
                beginPlayback(startId)
            }
        }
        return START_NOT_STICKY
    }

    private fun beginPlayback(startId: Int) {
        latestStartId = startId
        createNotificationChannel()
        startForeground(PLAYBACK_NOTIFICATION_ID, playbackNotification(requestedSurah))
        abandonAudioFocus()
        releasePlayer()
        val surahNumber = requestedSurah
        Thread {
            val file = QuranAudioFiles.ensureAvailable(this, surahNumber)
            runOnMain {
                if (startId != latestStartId) return@runOnMain
                if (file == null) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    showAudioUnavailable()
                    stopSelf(startId)
                    return@runOnMain
                }
                prepareAndPlay(file.absolutePath, surahNumber, startId)
            }
        }.start()
    }

    private fun prepareAndPlay(filePath: String, surahNumber: Int, startId: Int) {
        val mediaPlayer = MediaPlayer()
        player = mediaPlayer
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        try {
            mediaPlayer.setAudioAttributes(attributes)
            mediaPlayer.setDataSource(filePath)
            mediaPlayer.setOnPreparedListener { preparedPlayer ->
                if (!requestAudioFocus(attributes)) {
                    stopSelf(startId)
                    return@setOnPreparedListener
                }
                preparedPlayer.start()
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(PLAYBACK_NOTIFICATION_ID, playbackNotification(surahNumber, isPlaying = true))
            }
            mediaPlayer.setOnCompletionListener { stopPlayback() }
            mediaPlayer.setOnErrorListener { _, _, _ ->
                showAudioUnavailable()
                stopPlayback()
                true
            }
            mediaPlayer.prepareAsync()
        } catch (_: Exception) {
            showAudioUnavailable()
            stopPlayback()
        }
    }

    private fun requestAudioFocus(attributes: AudioAttributes): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(audioFocusListener)
                .setWillPauseWhenDucked(true)
                .build()
            focusRequest = request
            audioManager.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(
                audioFocusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private fun playbackNotification(surahNumber: Int, isPlaying: Boolean = false) =
        NotificationCompat.Builder(this, PLAYBACK_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_mujahid)
            .setLargeIcon(appLogo())
            .setContentTitle("تلاوة القرآن")
            .setContentText(if (isPlaying) "تشغيل سورة رقم $surahNumber" else "جارٍ تجهيز التلاوة")
            .setColor(0xFF153D32.toInt())
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(android.R.drawable.ic_media_pause, "إيقاف", stopPendingIntent())
            .build()

    private fun stopPendingIntent(): PendingIntent {
        val stopIntent = Intent(this, QuranPlaybackService::class.java).apply {
            action = ACTION_STOP
        }
        return PendingIntent.getService(
            this,
            REQUEST_STOP,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun showAudioUnavailable() {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            action = MainActivity.ACTION_CHOOSE_SURAH
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            REQUEST_UNAVAILABLE,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(this, MusicDetectionListener.CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_mujahid)
            .setLargeIcon(appLogo())
            .setContentTitle("التلاوات هتتضاف قريبًا")
            .setContentText("اختار سورة، وشغّلها أوفلاين أول ما ملفها يبقى جاهز.")
            .setColor(0xFF153D32.toInt())
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
            .notify(UNAVAILABLE_NOTIFICATION_ID, notification)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(
                NotificationChannel(
                    PLAYBACK_CHANNEL_ID,
                    "تشغيل القرآن",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply { description = "التحكم في التلاوة أثناء تشغيلها" },
            )
            manager.createNotificationChannel(
                NotificationChannel(
                    MusicDetectionListener.CHANNEL_ID,
                    "جاهد نفسك",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
        }
    }

    private fun appLogo() = runCatching {
        assets.open("flutter_assets/assets/images/app/app-icon.png").use {
            BitmapFactory.decodeStream(it)
        }
    }.getOrNull()

    private fun releasePlayer() {
        player?.let { current ->
            runCatching { current.setOnPreparedListener(null) }
            runCatching { current.setOnCompletionListener(null) }
            runCatching { current.setOnErrorListener(null) }
            runCatching { current.stop() }
            runCatching { current.release() }
        }
        player = null
    }

    private fun stopPlayback() {
        releasePlayer()
        abandonAudioFocus()
        stopForeground(STOP_FOREGROUND_REMOVE)
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(PLAYBACK_NOTIFICATION_ID)
        stopSelf()
    }

    private fun abandonAudioFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let(audioManager::abandonAudioFocusRequest)
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(audioFocusListener)
        }
    }

    private fun runOnMain(block: () -> Unit) {
        android.os.Handler(mainLooper).post(block)
    }

    override fun onDestroy() {
        releasePlayer()
        abandonAudioFocus()
        super.onDestroy()
    }

    companion object {
        const val ACTION_PLAY = "com.example.mujahid.PLAY_LOCAL_QURAN"
        const val ACTION_STOP = "com.example.mujahid.STOP_LOCAL_QURAN"
        const val EXTRA_SURAH = "surah_number"
        private const val PLAYBACK_CHANNEL_ID = "offline_quran_playback"
        private const val PLAYBACK_NOTIFICATION_ID = 7320
        private const val UNAVAILABLE_NOTIFICATION_ID = 7321
        private const val REQUEST_STOP = 7322
        private const val REQUEST_UNAVAILABLE = 7323
    }
}
