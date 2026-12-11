package com.example.mujahid

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.session.MediaController
import android.media.session.MediaSession
import android.media.session.MediaSessionManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File

class MusicDetectionListener : NotificationListenerService() {
    private val trackedControllers = mutableMapOf<MediaSession.Token, MediaController>()
    private val callbacks = mutableMapOf<MediaSession.Token, MediaController.Callback>()
    private val lastTrackBySession = mutableMapOf<MediaSession.Token, String>()
    private val recentlyNotifiedTracks = linkedMapOf<String, Long>()
    private var lastNotificationAt = 0L
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sessionManager: MediaSessionManager? = null
    private var sessionsListener: MediaSessionManager.OnActiveSessionsChangedListener? = null
    private var sessionListenerRegistered = false
    private var commandReceiverRegistered = false

    private val commandReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == ACTION_REFRESH) refreshSessions()
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        ensureNotificationChannel()
        if (!commandReceiverRegistered) {
            ContextCompat.registerReceiver(
                this,
                commandReceiver,
                IntentFilter(ACTION_REFRESH),
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
            commandReceiverRegistered = true
        }
        val manager = getSystemService(MEDIA_SESSION_SERVICE) as MediaSessionManager
        sessionManager = manager
        if (sessionsListener == null) {
            sessionsListener = MediaSessionManager.OnActiveSessionsChangedListener { sessions ->
                if (musicPreferences().getBoolean("monitoring_enabled", false)) {
                    updateSessions(sessions.orEmpty())
                } else {
                    refreshSessions()
                }
            }
        }
        refreshSessions()
    }

    override fun onListenerDisconnected() {
        clearControllers()
        detachSessionListener()
        super.onListenerDisconnected()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && hasNotificationListenerAccess()) {
            mainHandler.postDelayed({
                if (hasNotificationListenerAccess()) {
                    runCatching {
                        requestRebind(ComponentName(this, MusicDetectionListener::class.java))
                    }
                }
            }, 1_000)
        }
    }

    override fun onDestroy() {
        clearControllers()
        if (commandReceiverRegistered) {
            runCatching { unregisterReceiver(commandReceiver) }
            commandReceiverRegistered = false
        }
        detachSessionListener()
        super.onDestroy()
    }

    // Notification text is deliberately never inspected. Only public media-session playback state is used.
    override fun onNotificationPosted(sbn: StatusBarNotification?) = Unit

    private fun refreshSessions() {
        if (!musicPreferences().getBoolean("monitoring_enabled", false)) {
            detachSessionListener()
            clearControllers()
            return
        }
        val manager = sessionManager ?: return
        val listener = sessionsListener ?: return
        if (!sessionListenerRegistered) {
            try {
                manager.addOnActiveSessionsChangedListener(
                    listener,
                    ComponentName(this, MusicDetectionListener::class.java),
                    mainHandler,
                )
                sessionListenerRegistered = true
            } catch (_: SecurityException) {
                return
            }
        }
        val active = try {
            manager.getActiveSessions(ComponentName(this, MusicDetectionListener::class.java))
        } catch (_: SecurityException) {
            null
        }.orEmpty()
        updateSessions(active)
    }

    private fun detachSessionListener() {
        if (!sessionListenerRegistered) return
        sessionsListener?.let { listener ->
            runCatching { sessionManager?.removeOnActiveSessionsChangedListener(listener) }
        }
        sessionListenerRegistered = false
    }

    private fun updateSessions(sessions: List<MediaController>) {
        if (!musicPreferences().getBoolean("monitoring_enabled", false)) {
            clearControllers()
            return
        }

        val externalSessions = sessions.filter { it.packageName != packageName }
        val activeTokens = externalSessions.map { it.sessionToken }.toSet()
        (trackedControllers.keys - activeTokens).forEach(::removeController)

        externalSessions.forEach { controller ->
            val token = controller.sessionToken
            if (!callbacks.containsKey(token)) {
                val callback = object : MediaController.Callback() {
                    override fun onPlaybackStateChanged(state: android.media.session.PlaybackState?) {
                        handlePlaybackState(token, controller, state)
                    }

                    override fun onMetadataChanged(metadata: android.media.MediaMetadata?) {
                        handlePlaybackState(token, controller, controller.playbackState)
                    }

                    override fun onSessionDestroyed() {
                        removeController(token)
                    }
                }
                callbacks[token] = callback
                trackedControllers[token] = controller
                runCatching { controller.registerCallback(callback, mainHandler) }
            }
            handlePlaybackState(token, controller, controller.playbackState)
        }
    }

    private fun handlePlaybackState(
        token: MediaSession.Token,
        controller: MediaController,
        state: android.media.session.PlaybackState?,
    ) {
        if (state?.state != android.media.session.PlaybackState.STATE_PLAYING) {
            if (state?.state == android.media.session.PlaybackState.STATE_STOPPED ||
                state?.state == android.media.session.PlaybackState.STATE_NONE
            ) {
                lastTrackBySession.remove(token)
            }
            return
        }
        if (!musicPreferences().getBoolean("monitoring_enabled", false)) return

        val metadata = controller.metadata
        val mediaId = metadata?.getString(android.media.MediaMetadata.METADATA_KEY_MEDIA_ID)
        val title = metadata?.getString(android.media.MediaMetadata.METADATA_KEY_TITLE)
            ?: controller.queue?.firstOrNull()?.description?.title?.toString()
        val artist = metadata?.getString(android.media.MediaMetadata.METADATA_KEY_ARTIST)
            ?: controller.queue?.firstOrNull()?.description?.subtitle?.toString()
        val normalizedTitle = title?.trim()?.lowercase().orEmpty()
        val normalizedArtist = artist?.trim()?.lowercase().orEmpty()
        val trackKey = when {
            normalizedTitle.isNotEmpty() || normalizedArtist.isNotEmpty() ->
                "song|$normalizedTitle|$normalizedArtist"
            !mediaId.isNullOrBlank() -> "media|${controller.packageName}|$mediaId"
            else -> "session|${controller.packageName}|${token.hashCode()}"
        }
        if (lastTrackBySession[token] == trackKey) return

        lastTrackBySession[token] = trackKey
        if (!shouldNotifyForTrack(trackKey)) return
        showEncouragementNotification()
    }

    private fun shouldNotifyForTrack(trackKey: String): Boolean {
        val now = System.currentTimeMillis()
        val iterator = recentlyNotifiedTracks.entries.iterator()
        while (iterator.hasNext()) {
            if (now - iterator.next().value > TRACK_DEDUPE_WINDOW_MS) iterator.remove()
        }
        if (recentlyNotifiedTracks.containsKey(trackKey)) return false

        // A brief global quiet window absorbs duplicate callbacks while players update metadata.
        recentlyNotifiedTracks[trackKey] = now
        while (recentlyNotifiedTracks.size > MAX_RECENT_TRACKS) {
            recentlyNotifiedTracks.remove(recentlyNotifiedTracks.keys.first())
        }
        if (now - lastNotificationAt < NOTIFICATION_DEBOUNCE_MS) return false

        lastNotificationAt = now
        return true
    }

    private fun showEncouragementNotification() {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED
        ) return

        val copy = nextEncouragement()
        val selectedSurah = musicPreferences().getInt("selected_surah", 1)
        val playIntent = Intent(this, QuranPlaybackService::class.java).apply {
            action = QuranPlaybackService.ACTION_PLAY
            putExtra(QuranPlaybackService.EXTRA_SURAH, selectedSurah)
        }
        val playPendingIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            PendingIntent.getForegroundService(
                this,
                selectedSurah,
                playIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        } else {
            PendingIntent.getService(
                this,
                selectedSurah,
                playIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val chooseIntent = Intent(this, MainActivity::class.java).apply {
            action = MainActivity.ACTION_CHOOSE_SURAH
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val choosePendingIntent = PendingIntent.getActivity(
            this,
            REQUEST_CHOOSE_SURAH,
            chooseIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val openIntent = Intent(this, MainActivity::class.java).apply {
            action = MainActivity.ACTION_CHOOSE_SURAH
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPendingIntent = PendingIntent.getActivity(
            this,
            REQUEST_OPEN_CHALLENGE,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_mujahid)
            .setLargeIcon(appLogo())
            .setContentTitle("جاهد نفسك")
            .setContentText(copy)
            .setStyle(NotificationCompat.BigTextStyle().bigText(copy))
            .setColor(0xFF153D32.toInt())
            .setCategory(NotificationCompat.CATEGORY_RECOMMENDATION)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setOnlyAlertOnce(false)
            .setContentIntent(openPendingIntent)
            .addAction(android.R.drawable.ic_media_play, "شغّل القرآن", playPendingIntent)
            .addAction(android.R.drawable.ic_menu_search, "اختار سورة", choosePendingIntent)
            .build()
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
            .notify(NOTIFICATION_ID, notification)
    }

    private fun nextEncouragement(): String {
        val preferences = musicPreferences()
        val previous = preferences.getInt("last_message", -1)
        val candidates = ENCOURAGEMENTS.indices.filter { it != previous }
        val next = candidates.random()
        preferences.edit().putInt("last_message", next).apply()
        return ENCOURAGEMENTS[next]
    }

    private fun appLogo(): Bitmap? = runCatching {
        assets.open("flutter_assets/assets/images/app/app-icon.png").use {
            BitmapFactory.decodeStream(it)
        }
    }.getOrNull()

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "جاهد نفسك",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "تذكير لطيف عند بدء تشغيل الوسائط"
            }
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                .createNotificationChannel(channel)
        }
    }

    private fun removeController(token: MediaSession.Token) {
        callbacks.remove(token)?.let { callback ->
            trackedControllers[token]?.let { controller ->
                runCatching { controller.unregisterCallback(callback) }
            }
        }
        trackedControllers.remove(token)
        lastTrackBySession.remove(token)
    }

    private fun clearControllers() {
        callbacks.keys.toList().forEach(::removeController)
    }

    private fun musicPreferences() = getSharedPreferences("MusicDetectionPrefs", MODE_PRIVATE)

    private fun hasNotificationListenerAccess(): Boolean {
        val enabled = android.provider.Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val component = ComponentName(this, MusicDetectionListener::class.java)
        return enabled.split(':').any { ComponentName.unflattenFromString(it) == component }
    }

    companion object {
        const val CHANNEL_ID = "music_challenge"
        const val NOTIFICATION_ID = 7314
        const val ACTION_REFRESH = "com.example.mujahid.REFRESH_MUSIC_SESSIONS"
        private const val REQUEST_CHOOSE_SURAH = 7315
        private const val REQUEST_OPEN_CHALLENGE = 7316
        private const val TRACK_DEDUPE_WINDOW_MS = 15 * 60 * 1000L
        private const val NOTIFICATION_DEBOUNCE_MS = 2_500L
        private const val MAX_RECENT_TRACKS = 64

        private val ENCOURAGEMENTS = listOf(
            "يا بطل، بدّل الموجة وخليها آيات 🎧",
            "الـplaylist بتقول: دوري أرتاح شوية 😄 اختار سورة تحبها.",
            "قلبك يستاهل يسمع كلام ربنا؛ جرّب القرآن النهارده 🌿",
            "إشارة لطيفة من مُجاهد: سورة بتحبها مستنياك 🤍",
            "مش هنحكم على الأغنية… بس نرشحلك آيات تروق بالك 😌",
            "خطوة صغيرة، وربنا يجزيك خير على مجاهدتك 🌱",
            "لو تحب، بدّل السماع بتلاوة تشرح صدرك.",
            "زر القرآن هنا… واختيار السورة على مزاجك 🎙️",
            "نغيّر الجو؟ القرآن دايمًا اختيار ينوّر القلب.",
            "الأغاني واخدة دورها؛ ندي القرآن فرصة؟ 😄",
            "خلي السماعة النهارده أقرب للي يطمن قلبك.",
            "مجاهدة بسيطة منك، وربنا يقوّيك ويكتب أجرك 🤲",
            "بدّلها بسورة بتحبها، يمكن تكون أحلى استراحة اليوم.",
            "مشوارك جميل، وكل مرة تختار فيها القرآن تُحسب لك بإذن الله.",
            "لو بتحاول تقلل الأغاني، ابدأ بسورة قصيرة بتحبها 🌿",
            "خلي اختيارك النهارده يقرّبك من ربنا، وربنا يثبتك 🤍",
            "القرآن صاحب حلو للقلب… مستنيك تختار سورتك.",
            "خذ دقيقة لنفسك، واسمع آيات تهدي بالك.",
            "كل محاولة منك لها قيمة؛ ربنا عالم بنيّتك ومجاهدتك.",
            "بدّلها بتلاوة تريح قلبك، واحتسبها عند ربنا.",
            "أنت قدّها! اختار سورة وخلي وقتك عامر بالخير 💚",
            "مش لازم تبدأ كتير؛ آيات قليلة بقلب حاضر بداية جميلة.",
            "خلّي اللي شغال دلوقتي قرآن، يمكن يومك كله يروق.",
            "صوت القرآن يليق بوقتك… اختار سورة بتحبها.",
            "كل مرة تختار فيها الخير، ربنا يقوّيك ويكتب أجرك.",
            "خدها إشارة حلوة: افتح باب القرآن ولو لدقايق.",
            "لو نفسك تبعد عن الأغاني، خليك رفيق بنفسك وابدأ خطوة خطوة.",
            "اختيارك للقرآن عبادة جميلة؛ ربنا يتقبل منك 🤲",
            "سيب للسماعة فرصة تسمّع قلبك كلام ربنا.",
            "سورة واحدة ممكن تغيّر مودك للأحسن… تختار إيه؟",
            "ربنا يشرح صدرك ويعينك على كل اختيار يرضيه.",
            "التغيير بيبدأ باختيار صغير؛ ابدأ بتلاوة بتحبها.",
            "معاك لحظة؟ خليها مع القرآن، وربنا يبارك في وقتك.",
            "فكّر في اللي يطمن قلبك، وخلي القرآن اختيارك دلوقتي.",
            "ربنا يكتب لك أجر النية والمحاولة، ويقوّيك على الخير.",
            "نبدّل الأجواء؟ اختار سورة وخليها رفيقة مشوارك ✨",
            "القرآن قريب… اختار سورة وخد استراحة تليق بقلبك.",
            "كل رجوع للخير يستاهل تبدأه من جديد؛ ربنا يعينك.",
            "يا صاحبي، آيات بسيطة دلوقتي ممكن تشرح صدرك طول اليوم.",
            "لو بتجاهد نفسك، فربنا شايف سعيك… كمّل برفق وثبات.",
        )
    }
}

object QuranAudioFiles {
    private const val ASSET_DIRECTORY = "flutter_assets/assets/audio/quran"

    fun availableSurahs(context: Context): Set<Int> {
        val available = mutableSetOf<Int>()
        val localDirectory = File(context.filesDir, "quran")
        localDirectory.listFiles().orEmpty().forEach { file ->
            surahNumber(file.name)?.let(available::add)
        }
        runCatching { context.assets.list(ASSET_DIRECTORY).orEmpty() }
            .getOrDefault(emptyArray())
            .forEach { name -> surahNumber(name)?.let(available::add) }
        return available
    }

    @Synchronized
    fun ensureAvailable(context: Context, number: Int): File? {
        if (number !in 1..114) return null
        val directory = File(context.filesDir, "quran")
        val target = File(directory, "%03d.mp3".format(number))
        if (target.isFile && target.length() > 0) return target
        return try {
            directory.mkdirs()
            context.assets.open("$ASSET_DIRECTORY/${target.name}").use { input ->
                target.outputStream().use(input::copyTo)
            }
            target.takeIf { it.length() > 0 }
        } catch (_: Exception) {
            target.delete()
            null
        }
    }

    private fun surahNumber(fileName: String): Int? {
        val match = Regex("^(\\d{3})\\.mp3$", RegexOption.IGNORE_CASE).matchEntire(fileName)
        return match?.groupValues?.get(1)?.toIntOrNull()?.takeIf { it in 1..114 }
    }
}
